import 'package:veyra/app/privacy.dart';

import 'package:go_router/go_router.dart';

import 'package:veyra/core/design_system/ui.dart';
import 'package:veyra/core/models/entities.dart';
import 'package:veyra/app/providers.dart';
import 'package:veyra/features/chat/presentation/screens/conversation_screen.dart';
import 'package:veyra/features/chat/data/repositories/supabase_chat_repository.dart';

class ChatHome extends StatelessWidget {
  const ChatHome({this.id, this.archive = false, super.key});
  final String? id;
  final bool archive;
  @override
  Widget build(BuildContext c) {
    final wide = MediaQuery.sizeOf(c).width >= 760;
    final list = RoomList(archive: archive, selected: id);
    if (!wide) {
      return id == null ? list : ConversationScreen(id!, key: ValueKey(id));
    }
    return Row(
      children: [
        SizedBox(
          width: MediaQuery.sizeOf(c).width >= 1100 ? 350 : 295,
          child: list,
        ),
        Container(width: 1, color: resolve(c, line)),
        Expanded(
          child: id == null
              ? const AppPageScaffold(
                  child: AppEmptyState(
                    LucideIcons.messagesSquare,
                    'Your conversations',
                    'Select a chat to read and reply.',
                  ),
                )
              : ConversationScreen(id!, key: ValueKey(id)),
        ),
      ],
    );
  }
}

class RoomList extends ConsumerStatefulWidget {
  const RoomList({super.key, this.archive = false, this.selected});
  final bool archive;
  final String? selected;
  @override
  ConsumerState<RoomList> createState() => _RoomListState();
}

class _RoomListState extends ConsumerState<RoomList> {
  String query = '';
  int filter = 0;
  Future<void> menu(ChatRoom r) async {
    final repo = ref.read(chatRepositoryProvider);
    if (ref.read(liveProvider) != null) {
      final muted = ref.read(muteProvider).value?.contains(r.id) ?? false;
      final cmd = await actions(context, r.name, [
        r.pinned ? 'Unpin' : 'Pin',
        muted ? 'Unmute' : 'Mute',
        if (r.unread > 0) 'Mark as read',
      ]);
      if (cmd == null || !mounted) return;
      await guarded(context, () async {
        if (cmd == 'Pin' || cmd == 'Unpin') {
          await repo.update(r.id, (v) => v.copyWith(pinned: !v.pinned));
        } else if (cmd == 'Mark as read') {
          await repo.update(r.id, (v) => v.copyWith(unread: 0));
        } else {
          await ref.read(supabaseChatRepositoryProvider)!.mute(r.id, !muted);
        }
      });
      return;
    }
    final choice = await actions(context, r.name, [
      r.pinned ? 'Unpin' : 'Pin',
      r.archived ? 'Restore' : 'Archive',
      'Mark as read',
      r.muted ? 'Unmute' : 'Mute',
      'Delete conversation',
    ]);
    if (!mounted) return;
    switch (choice) {
      case 'Pin':
      case 'Unpin':
        await repo.update(r.id, (v) => v.copyWith(pinned: !v.pinned));
      case 'Restore':
      case 'Archive':
        await repo.update(r.id, (v) => v.copyWith(archived: !v.archived));
      case 'Mark as read':
        await repo.update(r.id, (v) => v.copyWith(unread: 0));
      case 'Mute':
      case 'Unmute':
        await repo.update(r.id, (v) => v.copyWith(muted: !v.muted));
      case 'Delete conversation':
        if (await confirm(context, 'Delete conversation?', r.name)) {
          await repo.deleteRoom(r.id);
          if (mounted && widget.selected == r.id) context.go('/chats');
        }
    }
  }

  @override
  Widget build(BuildContext c) => AppPageScaffold(
    child: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (MediaQuery.viewInsetsOf(c).bottom == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 12, 4),
              child: Row(
                children: [
                  if (!widget.archive && MediaQuery.sizeOf(c).width < 600) ...[
                    const BrandMark(size: 36),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      widget.archive ? 'Archived' : 'Chats',
                      style: type(c, 23, weight: FontWeight.w700),
                    ),
                  ),
                  if (!widget.archive)
                    AppIconButton(
                      LucideIcons.userRound,
                      'Profile menu',
                      () => c.go('/settings'),
                    ),
                  if (!widget.archive && ref.watch(liveProvider) != null)
                    AppIconButton(
                      LucideIcons.users,
                      'Manage connections',
                      () => c.push('/chats/new?filter=connected'),
                    ),
                  if (!widget.archive && ref.watch(liveProvider) == null)
                    AppIconButton(
                      LucideIcons.archive,
                      'Archived chats',
                      () => c.go('/chats?archive=1'),
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: resolve(c, blue).withValues(alpha: .10),
                    ),
                    child: AppIconButton(
                      widget.archive
                          ? LucideIcons.chevronLeft
                          : LucideIcons.userRoundPlus,
                      widget.archive
                          ? 'Return to chats'
                          : ref.watch(liveProvider) == null
                          ? 'New chat'
                          : 'People',
                      () => widget.archive
                          ? c.go('/chats')
                          : c.push('/chats/new'),
                    ),
                  ),
                ],
              ),
            ),
          AppSearchBar(
            'Search conversations',
            (v) => setState(() => query = v.trim().toLowerCase()),
          ),
          if (MediaQuery.viewInsetsOf(c).bottom == 0)
            _InboxFilters(
              selected: filter,
              onSelect: (i) => setState(() => filter = i),
            ),
          Expanded(
            child: AsyncPanel(ref.watch(chatRoomsProvider), (rooms) {
              final shown =
                  rooms
                      .where(
                        (r) =>
                            r.archived == widget.archive &&
                            (filter != 1 || r.unread > 0) &&
                            (filter != 2 || r.pinned) &&
                            (r.name.toLowerCase().contains(query) ||
                                r.preview.toLowerCase().contains(query)),
                      )
                      .toList()
                    ..sort(
                      (a, b) => a.pinned == b.pinned
                          ? b.updated.compareTo(a.updated)
                          : a.pinned
                          ? -1
                          : 1,
                    );
              if (shown.isEmpty) {
                return ListView(
                  children: [
                    AppEmptyState(
                      LucideIcons.messagesSquare,
                      query.isNotEmpty
                          ? 'No matches'
                          : filter == 2
                          ? 'No pinned conversations'
                          : filter == 1
                          ? 'You’re caught up'
                          : 'No conversations yet',
                      query.isNotEmpty
                          ? 'Try a different name or message.'
                          : filter == 2
                          ? 'Hold a chat to pin it here.'
                          : filter == 1
                          ? 'New messages will appear here.'
                          : 'Use the icon at the top to start a conversation.',
                    ),
                  ],
                );
              }
              return ListView.builder(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: shown.length,
                itemBuilder: (c, i) {
                  final r = shown[i];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Dismissible(
                        key: ValueKey(r.id),
                        background: Container(
                          color: resolve(c, blue),
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.all(16),
                          child: const Icon(
                            LucideIcons.ellipsis,
                            color: CupertinoColors.white,
                          ),
                        ),
                        confirmDismiss: (_) async {
                          await menu(r);
                          return false;
                        },
                        child: GestureDetector(
                          onLongPress: () => menu(r),
                          child: AppAction(
                            color: r.id == widget.selected
                                ? resolve(c, blue).withValues(alpha: .08)
                                : null,
                            padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
                            onPressed: () {
                              ref
                                  .read(chatRepositoryProvider)
                                  .update(r.id, (v) => v.copyWith(unread: 0));
                              c.go('/chats/${r.id}');
                            },
                            child: Row(
                              children: [
                                AppAvatar(
                                  r.name,
                                  r.color,
                                  size: 44,
                                  group: r.type == ConversationType.group,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              r.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: type(
                                                c,
                                                15,
                                                weight: r.unread > 0
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          if (r.pinned)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                right: 6,
                                              ),
                                              child: Icon(
                                                LucideIcons.pin,
                                                size: 13,
                                                color: resolve(c, sub),
                                              ),
                                            ),
                                          Text(
                                            timeLabel(r.updated),
                                            style: type(
                                              c,
                                              12,
                                              color: r.unread > 0 ? blue : sub,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              ref.watch(
                                                    settingsProvider.select(
                                                      (v) => v.previews,
                                                    ),
                                                  )
                                                  ? r.preview
                                                  : 'Message',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: type(
                                                c,
                                                13,
                                                color: r.unread > 0 ? ink : sub,
                                              ),
                                            ),
                                          ),
                                          if (r.muted ||
                                              (ref
                                                      .watch(muteProvider)
                                                      .value
                                                      ?.contains(r.id) ??
                                                  false))
                                            const Icon(
                                              LucideIcons.bellOff,
                                              size: 14,
                                            ),
                                          if (r.unread > 0)
                                            Container(
                                              margin: const EdgeInsets.only(
                                                left: 8,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: resolve(c, blue),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                r.unread > 99
                                                    ? '99+'
                                                    : '${r.unread}',
                                                semanticsLabel:
                                                    '${r.unread} unread',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: resolve(c, bg),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(left: 72, right: 16),
                        height: 1 / MediaQuery.devicePixelRatioOf(c),
                        color: resolve(c, line),
                      ),
                    ],
                  );
                },
              );
            }),
          ),
        ],
      ),
    ),
  );
}

class _InboxFilters extends StatelessWidget {
  const _InboxFilters({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext c) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    child: Row(
      children: [
        for (final (i, label) in const [
          'All chats',
          'Unread',
          'Pinned',
        ].indexed)
          Semantics(
            selected: selected == i,
            child: AppAction(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              onPressed: () => onSelect(i),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: type(
                      c,
                      13,
                      weight: FontWeight.w600,
                      color: selected == i ? blue : sub,
                    ),
                  ),
                  const SizedBox(height: 5),
                  AnimatedContainer(
                    duration: Duration(
                      milliseconds: MediaQuery.disableAnimationsOf(c) ? 0 : 180,
                    ),
                    curve: Curves.easeOutCubic,
                    height: 2,
                    width: selected == i ? 22 : 0,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      color: resolve(c, blue),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class NewChatScreen extends ConsumerStatefulWidget {
  const NewChatScreen({this.connected = false, super.key});
  final bool connected;
  @override
  ConsumerState<NewChatScreen> createState() => _NewChatState();
}

class _NewChatState extends ConsumerState<NewChatScreen> {
  final selected = <String>{};
  String q = '';
  late int filter = widget.connected ? 1 : 0;
  @override
  Widget build(BuildContext c) {
    final live = ref.watch(supabaseChatRepositoryProvider);
    if (live != null) {
      return AppPageScaffold(
        navigationBar: AppTopBar(
          title: Text(widget.connected ? 'Manage connections' : 'People'),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSearchBar(
                'Name or username',
                (v) => setState(
                  () => q = v.trim().toLowerCase().replaceFirst('@', ''),
                ),
              ),
              Choices(
                const ['Everyone', 'Connections', 'Requests', 'Discover'],
                filter,
                (i) => setState(() => filter = i),
              ),
              Expanded(
                child: AsyncPanel(ref.watch(discoverableUsersProvider), (
                  users,
                ) {
                  final matches = users
                      .where(
                        (u) =>
                            '${u.name} ${u.username}'.toLowerCase().contains(q),
                      )
                      .toList();
                  final groups = <UserConnectionStatus, String>{
                    if (filter == 0 || filter == 2)
                      UserConnectionStatus.incoming: 'Incoming',
                    if (filter == 0 || filter == 1)
                      UserConnectionStatus.connected: 'Connected',
                    if (filter == 0 || filter == 2)
                      UserConnectionStatus.outgoing: 'Sent',
                    if (filter == 0 || filter == 3)
                      UserConnectionStatus.none: 'Discover',
                  };
                  return ListView(
                    padding: const EdgeInsets.only(bottom: 20),
                    children: [
                      if (!matches.any(
                        (u) => groups.containsKey(u.connectionState),
                      ))
                        AppEmptyState(
                          LucideIcons.users,
                          q.isEmpty ? 'Nothing here yet' : 'No matches',
                          q.isEmpty
                              ? 'Explore other people using the filters above.'
                              : 'Check the spelling or clear your search.',
                        ),
                      for (final group in groups.entries)
                        if (matches.any(
                          (u) => u.connectionState == group.key,
                        )) ...[
                          AppSection(group.value),
                          for (final user in matches.where(
                            (u) => u.connectionState == group.key,
                          ))
                            _Person(user, live, key: ValueKey(user.id)),
                        ],
                    ],
                  );
                }),
              ),
            ],
          ),
        ),
      );
    }
    return AppPageScaffold(
      navigationBar: const AppTopBar(title: Text('New conversation')),
      child: SafeArea(
        child: AsyncPanel(
          ref.watch(contactsProvider),
          (all) => ListView(
            children: [
              AppSearchBar(
                'Find a contact',
                (v) => setState(() => q = v.toLowerCase()),
              ),
              const AppSection('Demo contacts'),
              for (final person in all.where(
                (p) => p.name.toLowerCase().contains(q),
              ))
                AppListTile(
                  person.name,
                  subtitle: person.detail,
                  leading: AppAvatar(person.name, person.color),
                  trailing: Icon(
                    selected.contains(person.id)
                        ? LucideIcons.circleCheck
                        : LucideIcons.circle,
                  ),
                  onTap: () => setState(() {
                    if (!selected.remove(person.id)) selected.add(person.id);
                  }),
                ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: AppButton(
                  selected.length > 1 ? 'Create group' : 'Start chat',
                  selected.isEmpty
                      ? null
                      : () async {
                          final people = all
                              .where((p) => selected.contains(p.id))
                              .toList();
                          final name = people.length == 1
                              ? people.first.name
                              : await prompt(c, 'Group name');
                          if (name == null || !c.mounted) return;
                          final rooms = ref.read(chatRoomsProvider).value ?? [];
                          final existing = people.length == 1
                              ? rooms
                                    .where(
                                      (r) =>
                                          r.type == ConversationType.personal &&
                                          r.members.contains(people.first.id),
                                    )
                                    .firstOrNull
                              : null;
                          final repo = ref.read(chatRepositoryProvider);
                          final id =
                              existing?.id ?? await repo.create(name, people);
                          if (existing?.archived == true) {
                            await repo.update(
                              id,
                              (r) => r.copyWith(archived: false),
                            );
                          }
                          if (c.mounted) c.go('/chats/$id');
                        },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatDetails extends ConsumerWidget {
  const ChatDetails(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext c, WidgetRef ref) => AppPageScaffold(
    navigationBar: const AppTopBar(title: Text('Conversation details')),
    child: SafeArea(
      child: AsyncPanel(ref.watch(chatRoomsProvider), (rooms) {
        final r = rooms.where((r) => r.id == id).firstOrNull;
        if (r == null) {
          return const AppEmptyState(
            LucideIcons.search,
            'Conversation unavailable',
            'Choose another chat.',
          );
        }
        final contacts = ref.watch(contactsProvider).value ?? [];
        return ListView(
          children: [
            const SizedBox(height: 32),
            Center(
              child: AppAvatar(
                r.name,
                r.color,
                size: 72,
                group: r.type == ConversationType.group,
              ),
            ),
            Center(
              child: Text(r.name, style: type(c, 28, weight: FontWeight.bold)),
            ),
            const AppSection('Participants'),
            for (final p in contacts.where((p) => r.members.contains(p.id)))
              AppListTile(
                p.name,
                subtitle: p.detail,
                leading: AppAvatar(p.name, p.color),
              ),
            AppListTile(
              'Mute conversation',
              trailing: AppToggle(
                value: ref.watch(liveProvider) != null
                    ? ref.watch(muteProvider).value?.contains(id) ?? false
                    : r.muted,
                onChanged: (v) => ref.read(liveProvider) != null
                    ? guarded(
                        c,
                        () => ref
                            .read(supabaseChatRepositoryProvider)!
                            .mute(id, v),
                      )
                    : ref
                          .read(chatRepositoryProvider)
                          .update(id, (r) => r.copyWith(muted: v)),
              ),
            ),
          ],
        );
      }),
    ),
  );
}

class _Person extends ConsumerWidget {
  const _Person(this.user, this.live, {super.key});
  final DiscoverableUser user;
  final SupabaseChatRepository live;
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final connected = user.connectionState == UserConnectionStatus.connected;
    final status = presence(ref, user.id);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SoftButton(
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            children: [
              AppAvatar(user.name, user.contact.color, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type(c, 16, weight: FontWeight.w600),
                    ),
                    Text(
                      '@${user.username}',
                      style: type(c, 13, color: sub),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (status != 'Status hidden')
                      Text(
                        status,
                        style: type(
                          c,
                          12,
                          color: status == 'Online' ? blue : sub,
                        ),
                      ),
                  ],
                ),
              ),
              if (connected)
                AppIconButton(
                  LucideIcons.messagesSquare,
                  'Chat',
                  () => c.go('/chats/${user.connectionId}'),
                ),
              if (connected)
                AppIconButton(
                  LucideIcons.ellipsis,
                  'Manage connection',
                  () async {
                    final choice = await actions(c, user.name, ['Disconnect']);
                    if (choice == null || !c.mounted) return;
                    final ok = await confirm(
                      c,
                      'Disconnect from ${user.name}?',
                      'Direct chat pauses until you both reconnect. History stays saved. Disconnecting also ends membership in each other’s groups.',
                    );
                    if (ok && c.mounted) {
                      await guarded(
                        c,
                        () => live.disconnect(user.connectionId!),
                      );
                    }
                  },
                )
              else if (user.connectionState == UserConnectionStatus.outgoing)
                const Icon(LucideIcons.clock, semanticLabel: 'Requested')
              else
                SoftButton(
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      user.connectionState == UserConnectionStatus.incoming
                          ? 'Accept'
                          : user.connectionId == null
                          ? 'Connect'
                          : 'Reconnect',
                      style: type(c, 13, color: blue, weight: FontWeight.w600),
                    ),
                  ),
                  () => guarded(
                    c,
                    () => user.connectionState == UserConnectionStatus.incoming
                        ? live.acceptConnection(user.connectionId!)
                        : live.requestConnection(user.id),
                  ),
                  active: true,
                ),
            ],
          ),
        ),
        connected ? () => c.go('/chats/${user.connectionId}') : null,
      ),
    );
  }
}
