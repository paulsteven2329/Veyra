part of 'workspace.dart';

class Chats extends StatefulWidget {
  const Chats({super.key, required this.desk});
  final Desk desk;
  @override
  State<Chats> createState() => _Chats();
}

class _Chats extends State<Chats> {
  late final repo = widget.desk.repo!;
  late final people = repo.watchDiscoverableUsers();
  final message = TextEditingController();
  String? room;
  String query = '';
  bool unreadOnly = false;
  int limit = 40;
  late final rooms = repo.watchRooms();
  final search = TextEditingController();
  final drafts = <String, String>{};
  String stamp(DateTime value) {
    final local = value.toLocal();
    return DateUtils.isSameDay(local, DateTime.now())
        ? TimeOfDay.fromDateTime(local).format(context)
        : MaterialLocalizations.of(context).formatShortDate(local);
  }

  Stream<List<ChatMessage>>? messages;
  @override
  void dispose() {
    search.dispose();
    message.dispose();
    super.dispose();
  }

  void open(String? id) {
    setState(() {
      if (room != null) drafts[room!] = message.text;
      room = id;
      limit = 40;
      message.text = drafts[id] ?? '';
      messages = id == null ? null : repo.watchMessages(id);
    });
  }

  Future<void> options(Offset point, ChatMessage entry) async {
    final id = room;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        point & const Size(1, 1),
        Offset.zero & MediaQuery.sizeOf(context),
      ),
      items: [
        const PopupMenuItem(value: 'copy', child: Text('Copy message')),
        const PopupMenuItem(value: 'quote', child: Text('Quote in reply')),
        if (entry.author == 'me')
          const PopupMenuItem(value: 'delete', child: Text('Delete message')),
      ],
    );
    if (!mounted || id != room) return;
    if (choice == 'copy') {
      await Clipboard.setData(ClipboardData(text: entry.body));
      return;
    }
    if (choice == 'quote') {
      message.text =
          '> ${entry.body.replaceAll("\n", "\n> ")}\n${message.text}';
      message.selection = TextSelection.collapsed(offset: message.text.length);
    }
    if (choice == 'delete' &&
        entry.author == 'me' &&
        await confirm(
          context,
          'Delete message?',
          'This removes your message from the conversation.',
        ) &&
        mounted) {
      await widget.desk.guard(() => repo.deleteMessage(entry.id));
    }
  }

  void send() {
    final text = message.text.trim(), id = room;
    if (text.isEmpty || id == null) return;
    widget.desk.guard(() async {
      await repo.sendMessage(
        ChatMessage(
          id: uuid.v4(),
          roomId: id,
          author: 'me',
          body: text,
          created: DateTime.now().toUtc(),
          status: MessageStatus.sending,
          type: MessageType.text,
          reply: '',
          attachment: null,
          reactions: const [],
          edited: false,
        ),
      );
      if (!mounted) return;
      if (drafts[id]?.trim() == text) drafts.remove(id);
      if (room == id && message.text.trim() == text) message.clear();
    });
  }

  @override
  Widget build(BuildContext c) => StreamBuilder(
    stream: people,
    builder: (c, s) {
      if (s.hasError) return Center(child: hint('Unable to load connections.'));
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final list = s.data!;
      final peer = list
          .where(
            (p) =>
                p.connectionState == UserConnectionStatus.connected &&
                p.connectionId == room,
          )
          .firstOrNull;
      final directory = StreamBuilder(
        stream: rooms,
        builder: (c, snapshot) {
          final byId = {for (final r in snapshot.data ?? <ChatRoom>[]) r.id: r};
          final visible = list
              .where(
                (e) =>
                    e.name.toLowerCase().contains(query) &&
                    (!unreadOnly || (byId[e.connectionId]?.unread ?? 0) > 0),
              )
              .toList();
          visible.sort(
            (a, b) =>
                (byId[b.connectionId]?.updated.millisecondsSinceEpoch ?? 0)
                    .compareTo(
                      byId[a.connectionId]?.updated.millisecondsSinceEpoch ?? 0,
                    ),
          );
          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              title('Chats'),
              gap,
              TextField(
                controller: search,
                onChanged: (v) =>
                    setState(() => query = v.trim().toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Search people',
                  prefixIcon: Icon(LucideIcons.search, size: 18),
                ),
              ),
              gap,
              Wrap(
                spacing: 8,
                children: [
                  for (final on in [false, true])
                    ChoiceChip(
                      label: Text(on ? 'Unread' : 'All'),
                      selected: unreadOnly == on,
                      onSelected: (_) => setState(() => unreadOnly = on),
                    ),
                ],
              ),
              if (snapshot.hasError) hint('Conversation previews unavailable.'),
              if (visible.isEmpty)
                hint(
                  unreadOnly ? 'No unread messages.' : 'No other users found.',
                ),
              for (final p in visible)
                ListTile(
                  leading: Badge.count(
                    count: byId[p.connectionId]?.unread ?? 0,
                    isLabelVisible: (byId[p.connectionId]?.unread ?? 0) > 0,
                    backgroundColor: Theme.of(c).colorScheme.primary,
                    textColor: Theme.of(c).colorScheme.onPrimary,
                    child: CircleAvatar(
                      radius: 18,
                      child: Text(
                        p.name.characters.firstOrNull?.toUpperCase() ?? '•',
                      ),
                    ),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  titleTextStyle: Theme.of(c).textTheme.titleSmall,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  trailing: p.connectionState != UserConnectionStatus.connected
                      ? null
                      : IconButton(
                          tooltip: 'Disconnect',
                          icon: const Icon(LucideIcons.userMinus, size: 18),
                          onPressed: () async {
                            if (await confirm(
                                  context,
                                  'Disconnect from ${p.name}?',
                                  'Direct history stays saved. Membership in groups owned by either of you ends for the other person.',
                                ) &&
                                mounted) {
                              await widget.desk.guard(
                                () => repo.disconnect(p.connectionId!),
                              );
                              if (mounted && room == p.connectionId) open(null);
                            }
                          },
                        ),
                  selected: peer == p,
                  selectedTileColor: Theme.of(c).colorScheme.primaryContainer,
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (byId[p.connectionId] case final r?)
                        Text(
                          stamp(r.updated),
                          style: Theme.of(c).textTheme.labelSmall,
                        ),
                    ],
                  ),
                  subtitle: Text(
                    switch (p.connectionState) {
                      UserConnectionStatus.connected =>
                        byId[p.connectionId]?.preview ?? 'Open conversation',
                      UserConnectionStatus.incoming => 'Accept request',
                      UserConnectionStatus.outgoing => 'Request sent',
                      _ => 'Connect',
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => switch (p.connectionState) {
                    UserConnectionStatus.connected => open(p.connectionId),
                    UserConnectionStatus.incoming => widget.desk.guard(
                      () => repo.acceptConnection(p.connectionId!),
                    ),
                    UserConnectionStatus.none => widget.desk.guard(
                      () => repo.requestConnection(p.id),
                    ),
                    _ => null,
                  },
                ),
            ],
          );
        },
      );
      final conversation = peer == null
          ? Center(child: hint('Choose a connection to chat.'))
          : Column(
              children: [
                ListTile(
                  leading: IconButton(
                    onPressed: () => open(null),
                    icon: const Icon(LucideIcons.arrowLeft),
                  ),
                  title: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        child: Text(
                          peer.name.characters.firstOrNull?.toUpperCase() ??
                              '•',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: title(peer.name, 18)),
                    ],
                  ),
                ),
                Expanded(
                  child: CustomPaint(
                    painter: ChatContours(Theme.of(c).colorScheme.primary),
                    child: StreamBuilder(
                      key: ValueKey(room),
                      stream: messages,
                      builder: (c, m) {
                        if (m.hasError) {
                          return Center(
                            child: hint('Unable to load messages.'),
                          );
                        }
                        final rows = m.data ?? [];
                        final id = room!;
                        if (rows.isNotEmpty &&
                            widget.desk.tab == WebPage.connect &&
                            (repo.latest[id]?.unread ?? 0) > 0) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted &&
                                room == id &&
                                widget.desk.tab == WebPage.connect &&
                                !web.document.hidden) {
                              unawaited(
                                repo
                                    .update(id, (r) => r.copyWith(unread: 0))
                                    .catchError((Object _) {
                                      if (mounted) {
                                        notice(
                                          context,
                                          'Could not save read position.',
                                        );
                                      }
                                    }),
                              );
                            }
                          });
                        }
                        return LayoutBuilder(
                          builder: (c, b) => ListView.builder(
                            reverse: true,
                            padding: const EdgeInsets.all(16),
                            itemCount:
                                rows.length + (rows.length >= limit ? 1 : 0),
                            itemBuilder: (c, i) {
                              if (i == rows.length) {
                                return TextButton(
                                  onPressed: () => setState(() {
                                    limit += 40;
                                    messages = repo.watchMessages(
                                      id,
                                      limit: limit,
                                    );
                                  }),
                                  child: const Text('Earlier messages'),
                                );
                              }
                              final entry = rows[i],
                                  mine = entry.author == 'me';
                              return Align(
                                alignment: mine
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: GestureDetector(
                                  onSecondaryTapDown: (d) =>
                                      options(d.globalPosition, entry),
                                  onLongPressStart: (d) =>
                                      options(d.globalPosition, entry),
                                  child: Container(
                                    margin: EdgeInsets.only(
                                      bottom:
                                          i > 0 &&
                                              rows[i - 1].author == entry.author
                                          ? 3
                                          : 10,
                                    ),
                                    constraints: BoxConstraints(
                                      maxWidth: math.min(
                                        620.0,
                                        b.maxWidth *
                                            (b.maxWidth < 600 ? .8 : .65),
                                      ),
                                    ),
                                    padding: const EdgeInsets.all(13),
                                    decoration: messageSurface(
                                      Theme.of(c).colorScheme.surface,
                                      Theme.of(c).colorScheme.primary,
                                      BorderRadius.circular(17),
                                      mine,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(entry.body),
                                        const SizedBox(height: 4),
                                        Text(
                                          stamp(entry.created),
                                          style: Theme.of(c)
                                              .textTheme
                                              .labelSmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.enter): send,
                    },
                    child: TextField(
                      controller: message,
                      minLines: 1,
                      maxLines: 5,
                      textInputAction: TextInputAction.newline,
                      decoration: InputDecoration(
                        hintText: 'Message',
                        suffixIcon: ValueListenableBuilder(
                          valueListenable: message,
                          builder: (_, v, _) => IconButton.filled(
                            tooltip: 'Send message',
                            onPressed:
                                v.text.trim().isEmpty || widget.desk.working
                                ? null
                                : send,
                            icon: const Icon(LucideIcons.send, size: 18),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
      return LayoutBuilder(
        builder: (_, b) => b.maxWidth < 680
            ? peer == null
                  ? directory
                  : conversation
            : Row(
                children: [
                  SizedBox(
                    width: b.maxWidth >= 1300 ? 370 : 308,
                    child: directory,
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: conversation),
                ],
              ),
      );
    },
  );
}
