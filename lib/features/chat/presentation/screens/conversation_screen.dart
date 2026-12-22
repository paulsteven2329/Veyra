import 'package:material_ui/material_ui.dart' show Theme;
import 'package:veyra/core/design_system/signal.dart';
import 'package:veyra/app/privacy.dart';

import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';

import 'package:veyra/app/providers.dart';
import 'package:veyra/core/design_system/ui.dart';
import 'package:veyra/core/models/entities.dart';
import 'package:veyra/features/chat/data/repositories/local_chat_repository.dart';

class DraftController extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => {};
  void set(String id, String text) => state = {...state, id: text};
}

final messageComposerProvider =
    NotifierProvider<DraftController, Map<String, String>>(DraftController.new);

class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen(this.id, {super.key});
  final String id;
  @override
  ConsumerState<ConversationScreen> createState() => _ConversationState();
}

class _ConversationState extends ConsumerState<ConversationScreen> {
  late final text = TextEditingController(
    text: ref.read(messageComposerProvider)[widget.id],
  );
  final scroll = ScrollController();
  AudioRecorder? recorder;
  AudioPlayer? player;
  StreamSubscription<PlayerState>? playback;
  String? playing;
  bool recording = false;
  int limit = 40;
  ChatMessage? replying, editing;
  Directory get media =>
      Directory(p.join(ref.read(directoryProvider).parent.path, 'attachments'));
  @override
  void dispose() {
    text.dispose();
    scroll.dispose();
    playback?.cancel();
    player?.dispose();
    recorder?.dispose();
    super.dispose();
  }

  Future<void> send([
    MessageAttachment? attachment,
    MessageType type = MessageType.text,
  ]) async {
    final body = attachment?.name ?? text.text.trim();
    if (body.isEmpty) return;
    final reply = replying;
    final repo = ref.read(chatRepositoryProvider), edit = editing;
    final m = makeMessage(
      widget.id,
      body,
      reply: replying?.body ?? '',
      type: type,
      attachment: attachment,
    );
    text.clear();
    ref.read(messageComposerProvider.notifier).set(widget.id, '');
    setState(() {
      editing = null;
      replying = null;
    });
    if (scroll.hasClients) {
      if (MediaQuery.disableAnimationsOf(context) || scroll.offset > 800) {
        scroll.jumpTo(0);
      } else {
        unawaited(
          scroll.animateTo(
            0,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    }
    try {
      if (edit == null) {
        await repo.sendMessage(m);
      } else {
        await repo.edit(edit.copyWith(body: body, edited: true));
      }
    } catch (e) {
      if (!mounted) return;
      if (attachment == null && text.text.isEmpty) {
        text.text = body;
        ref.read(messageComposerProvider.notifier).set(widget.id, body);
        setState(() {
          editing = edit;
          replying = reply;
        });
      }
      await alert(context, 'Couldn’t send message', e.toString());
    }
  }

  Future<void> attach() async {
    try {
      final choice = await actions(context, 'Attach to message', [
        'Image',
        'Document',
      ]);
      if (choice == null || !mounted) return;
      final result = await FilePicker.platform.pickFiles(
        type: choice == 'Image' ? FileType.image : FileType.any,
      );
      final f = result?.files.first;
      if (f?.path == null || !mounted) return;
      final id = uuid.v4();
      await media.create(recursive: true);
      final name = '$id${p.extension(f!.name)}';
      await File(f.path!).copy(p.join(media.path, name));
      if (!mounted) return;
      await send(
        MessageAttachment(id: id, name: f.name, path: name, kind: choice),
        choice == 'Image' ? MessageType.image : MessageType.document,
      );
    } catch (e) {
      if (mounted) await alert(context, 'Attachment unavailable', e.toString());
    }
  }

  Future<void> voice() async {
    try {
      final rec = recorder ??= AudioRecorder();
      if (recording) {
        final path = await rec.stop();
        if (!mounted) return;
        setState(() => recording = false);
        if (path != null) {
          await send(
            MessageAttachment(
              id: uuid.v4(),
              name: 'Voice note',
              path: p.basename(path),
              kind: 'Voice',
            ),
            MessageType.voice,
          );
        }
        return;
      }
      if (!await rec.hasPermission()) {
        if (mounted) {
          await alert(
            context,
            'Microphone access',
            'Allow microphone access in device settings to record a voice note.',
          );
        }
        return;
      }
      await media.create(recursive: true);
      await rec.start(
        const RecordConfig(),
        path: p.join(media.path, '${uuid.v4()}.m4a'),
      );
      if (mounted) setState(() => recording = true);
    } catch (e) {
      if (mounted) {
        setState(() => recording = false);
        await alert(context, 'Recording unavailable', e.toString());
      }
    }
  }

  Future<void> play(ChatMessage m) async {
    try {
      final audio = player ??= AudioPlayer();
      if (playing == m.id) {
        await audio.stop();
        if (mounted) setState(() => playing = null);
        return;
      }
      playback ??= audio.playerStateStream.listen((s) {
        if (mounted && s.processingState == ProcessingState.completed) {
          setState(() => playing = null);
        }
      });
      await audio.setFilePath(p.join(media.path, m.attachment!.path));
      if (!mounted) return;
      setState(() => playing = m.id);
      await audio.play();
    } catch (e) {
      if (mounted) await alert(context, 'Playback unavailable', e.toString());
    }
  }

  Future<void> menu(ChatMessage m) async {
    final repo = ref.read(chatRepositoryProvider);
    final cmd = await actions(context, 'Message', [
      if (ref.read(liveProvider) == null) 'Reply',
      if (ref.read(liveProvider) == null) 'React',
      'Copy',
      if (m.author == 'me' && m.type == MessageType.text) 'Edit',
      if (m.status == MessageStatus.failed) 'Retry',
      if (m.author == 'me' || ref.read(liveProvider) == null) 'Delete message',
    ]);
    if (!mounted) return;
    switch (cmd) {
      case 'Reply':
        setState(() {
          replying = m;
          editing = null;
        });
      case 'Edit':
        setState(() {
          text.text = m.body;
          editing = m;
          replying = null;
        });
      case 'Copy':
        await Clipboard.setData(ClipboardData(text: m.body));
      case 'React':
        final emoji = await actions(context, 'Reaction', [
          '❤️',
          '👍',
          '✨',
          '😂',
        ]);
        if (emoji != null) {
          await repo.edit(
            m.copyWith(
              reactions: [
                ...m.reactions.where((r) => r.author != 'me'),
                MessageReaction(emoji: emoji, author: 'me'),
              ],
            ),
          );
        }
      case 'Retry':
        await repo.retry(m);
      case 'Delete message':
        if (await confirm(
          context,
          'Delete message?',
          'Remove this message from the conversation?',
        )) {
          await repo.deleteMessage(m.id);
        }
    }
  }

  @override
  Widget build(BuildContext c) {
    final rooms = ref.watch(chatRoomsProvider);
    final messages = ref.watch(chatMessagesProvider((widget.id, limit)));
    final names = ref.watch(contactsProvider).value ?? [];
    final liveChat = ref.watch(supabaseChatRepositoryProvider) != null;
    ref.listen(chatRoomsProvider, (_, next) {
      final r = next.value?.where((r) => r.id == widget.id).firstOrNull;
      if (r != null &&
          r.unread > 0 &&
          GoRouterState.of(c).uri.path == '/chats/${widget.id}') {
        ref
            .read(chatRepositoryProvider)
            .update(widget.id, (r) => r.copyWith(unread: 0));
      }
    });
    return AppPageScaffold(
      backgroundColor: resolve(c, bg),
      child: SafeArea(
        child: AsyncPanel(rooms, (all) {
          final r = all.where((r) => r.id == widget.id).firstOrNull;
          if (r == null) {
            return const AppEmptyState(
              LucideIcons.search,
              'Conversation unavailable',
              'Choose another conversation.',
            );
          }
          final me = ref.watch(supabaseChatRepositoryProvider)?.me;
          final peer = r.members.where((id) => id != me).firstOrNull;
          final status = !liveChat
              ? 'Demo chat · Local only'
              : r.type == ConversationType.group
              ? '${r.members.length} members'
              : peer == null
              ? 'Status hidden'
              : presence(ref, peer);
          return Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                decoration: BoxDecoration(
                  color: resolve(c, surface),
                  border: Border(
                    bottom: BorderSide(
                      width: 1 / MediaQuery.devicePixelRatioOf(c),
                      color: resolve(c, line),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    if (MediaQuery.sizeOf(c).width < 760)
                      AppIconButton(
                        LucideIcons.chevronLeft,
                        'Back to chats',
                        () => c.go('/chats'),
                      )
                    else
                      const SizedBox(width: 12),
                    Stack(
                      children: [
                        AppAvatar(
                          r.name,
                          r.color,
                          size: 36,
                          group: r.type == ConversationType.group,
                        ),
                        if (status == 'Online')
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xff26ad79),
                                border: Border.all(
                                  width: 2,
                                  color: resolve(c, surface),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type(c, 15, weight: FontWeight.w600),
                          ),
                          Text(
                            status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type(c, 12, color: sub),
                          ),
                        ],
                      ),
                    ),
                    AppIconButton(
                      LucideIcons.info,
                      'Conversation details',
                      () => c.push('/chats/${r.id}/details'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CustomPaint(
                  painter: ChatContours(resolve(c, blue)),
                  child: AsyncPanel(messages, (items) {
                    if (items.isEmpty) {
                      return AppEmptyState(
                        LucideIcons.messageCircle,
                        'Start a conversation',
                        liveChat
                            ? 'Send your first message.'
                            : 'Replies in this chat are simulated.',
                      );
                    }
                    return ListView.builder(
                      reverse: true,
                      controller: scroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                      itemCount: items.length + (items.length == limit ? 1 : 0),
                      itemBuilder: (c, i) {
                        if (i == items.length) {
                          return AppAction(
                            onPressed: () => setState(() => limit += 40),
                            child: const Text('Load older messages'),
                          );
                        }
                        final m = items[i];
                        final day = m.created.toLocal();
                        final own = m.author == 'me';
                        final joinedAbove =
                            i + 1 < items.length && sameRun(m, items[i + 1]);
                        final joinedBelow = i > 0 && sameRun(m, items[i - 1]);
                        final bubble = MessageBubble(
                          message: m,
                          joinedAbove: joinedAbove,
                          joinedBelow: joinedBelow,
                          author:
                              !joinedAbove &&
                                  r.type == ConversationType.group &&
                                  !own
                              ? names
                                    .where((n) => n.id == m.author)
                                    .firstOrNull
                                    ?.name
                              : null,
                          onMenu: () => menu(m),
                          media: media,
                          playing: playing == m.id,
                          onPlay: () => play(m),
                        );
                        return Column(
                          key: ValueKey(m.id),
                          children: [
                            if (i == items.length - 1 ||
                                !DateUtilsLocal.same(
                                  day,
                                  items[i + 1].created.toLocal(),
                                ))
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                child: Text(
                                  conversationDay(day),
                                  style: type(c, 12, color: sub),
                                ),
                              ),
                            if (i == 0) Arrival(bubble) else bubble,
                            if (!liveChat &&
                                i == 0 &&
                                m.author == 'me' &&
                                m.status != MessageStatus.failed &&
                                m.status != MessageStatus.queued)
                              Text(
                                'Simulated reply pending…',
                                style: type(c, 12, color: sub),
                              ),
                          ],
                        );
                      },
                    );
                  }),
                ),
              ),
              if (replying != null || editing != null)
                Row(
                  children: [
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        '${editing != null ? "Editing" : "Replying to"}  ${(editing ?? replying)!.body}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    AppIconButton(
                      LucideIcons.x,
                      'Cancel',
                      () => setState(() {
                        replying = null;
                        editing = null;
                        text.clear();
                        ref
                            .read(messageComposerProvider.notifier)
                            .set(widget.id, '');
                      }),
                    ),
                  ],
                ),
              MessageComposer(
                text: text,
                onChanged: (v) => ref
                    .read(messageComposerProvider.notifier)
                    .set(widget.id, v),
                onSend: send,
                onAttach: liveChat ? null : attach,
                onVoice: liveChat ? null : voice,
                recording: recording,
              ),
            ],
          );
        }),
      ),
    );
  }
}

class MessageComposer extends StatelessWidget {
  const MessageComposer({
    required this.text,
    required this.onChanged,
    required this.onSend,
    required this.onAttach,
    required this.onVoice,
    required this.recording,
    super.key,
  });
  final TextEditingController text;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback? onAttach, onVoice;
  final bool recording;
  @override
  Widget build(BuildContext c) {
    final compact =
        MediaQuery.sizeOf(c).height - MediaQuery.viewInsetsOf(c).bottom < 360;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Container(
          margin: const EdgeInsets.fromLTRB(10, 6, 10, 8),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: resolve(c, surface),
            border: Border.all(color: resolve(c, line)),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            children: [
              if (onAttach != null)
                AppIconButton(LucideIcons.plus, 'Attach file', onAttach),
              Expanded(
                child: ComposerField(
                  text,
                  recording ? 'Recording…' : 'Message',
                  changed: onChanged,
                  maxLines: compact ? 1 : 4,
                ),
              ),
              ValueListenableBuilder(
                valueListenable: text,
                builder: (c, value, _) {
                  final typed = value.text.trim().isNotEmpty;
                  final voice = onVoice != null && (recording || !typed);
                  final enabled = voice || typed;
                  return AnimatedContainer(
                    duration: Duration(
                      milliseconds: MediaQuery.disableAnimationsOf(c) ? 0 : 160,
                    ),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: recording
                          ? const Color(0x20ff453a)
                          : resolve(c, blue).withValues(
                              alpha: typed && !voice
                                  ? 1
                                  : enabled
                                  ? .13
                                  : .04,
                            ),
                    ),
                    child: AppIconButton(
                      voice
                          ? (recording ? LucideIcons.square : LucideIcons.mic)
                          : LucideIcons.arrowUp,
                      voice
                          ? (recording
                                ? 'Finish voice note'
                                : 'Record voice note')
                          : 'Send message',
                      voice
                          ? onVoice
                          : typed
                          ? onSend
                          : null,
                      color: typed && !voice
                          ? Theme.of(c).colorScheme.onPrimary
                          : null,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

bool sameRun(ChatMessage a, ChatMessage b) =>
    a.author == b.author &&
    DateUtilsLocal.same(a.created.toLocal(), b.created.toLocal()) &&
    a.created.difference(b.created).abs() < const Duration(minutes: 5);

String conversationDay(DateTime day) {
  final now = DateTime.now();
  if (DateUtilsLocal.same(day, now)) return 'Today';
  if (DateUtilsLocal.same(day, DateTime(now.year, now.month, now.day - 1))) {
    return 'Yesterday';
  }
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${day.day} ${months[day.month - 1]} ${day.year}';
}

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    required this.message,
    required this.media,
    required this.playing,
    required this.onPlay,
    required this.onMenu,
    this.author,
    this.joinedAbove = false,
    this.joinedBelow = false,
    super.key,
  });
  final ChatMessage message;
  final Directory media;
  final bool playing;
  final VoidCallback onPlay, onMenu;
  final String? author;
  final bool joinedAbove, joinedBelow;
  @override
  Widget build(BuildContext c) {
    final m = message, own = m.author == 'me';
    const color = ink;
    final status = switch (m.status) {
      MessageStatus.queued => 'Queued',
      MessageStatus.sending => 'Sending…',
      MessageStatus.failed => 'Failed',
      MessageStatus.sent => 'Sent',
      MessageStatus.delivered => 'Delivered',
      MessageStatus.read => 'Read',
    };
    final failed = m.status == MessageStatus.failed;
    final radius = BorderRadius.circular(18).copyWith(
      topRight: own && joinedAbove ? const Radius.circular(6) : null,
      topLeft: !own && joinedAbove ? const Radius.circular(6) : null,
      bottomRight: own ? Radius.circular(joinedBelow ? 6 : 10) : null,
      bottomLeft: own ? null : Radius.circular(joinedBelow ? 6 : 10),
    );
    return Align(
      alignment: own ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: FractionallySizedBox(
          widthFactor: MediaQuery.sizeOf(c).width >= 1024 ? .65 : .80,
          child: Align(
            alignment: own ? Alignment.centerRight : Alignment.centerLeft,
            child: Semantics(
              button: true,
              label: 'Message actions',
              child: GestureDetector(
                onTap: onMenu,
                onLongPress: onMenu,
                child: Container(
                  margin: EdgeInsets.only(
                    top: joinedAbove ? 2 : 7,
                    bottom: joinedBelow ? 1 : 3,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration:
                      messageSurface(
                        resolve(c, surface),
                        resolve(c, blue),
                        radius,
                        own,
                      ).copyWith(
                        border: failed
                            ? Border.all(color: const Color(0xffd34c55))
                            : null,
                      ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (author != null)
                        Text(
                          author!,
                          style: type(
                            c,
                            12,
                            weight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                      if (m.reply.isNotEmpty)
                        Text(
                          '↳ ${m.reply}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: type(c, 12, color: color),
                        ),
                      if (m.type == MessageType.image && m.attachment != null)
                        Image.file(
                          File(p.join(media.path, m.attachment!.path)),
                          cacheWidth: 500,
                          height: 140,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Text('Image unavailable'),
                        ),
                      if (m.type == MessageType.voice)
                        CupertinoButton(
                          onPressed: onPlay,
                          child: Text(
                            playing ? 'Stop voice note' : 'Play voice note',
                            style: type(c, 16, color: color),
                          ),
                        )
                      else
                        Text(
                          m.body,
                          style: type(
                            c,
                            15,
                            color: color,
                          ).copyWith(height: 1.42),
                        ),
                      if (!joinedBelow ||
                          failed ||
                          m.edited ||
                          m.reactions.isNotEmpty ||
                          m.status == MessageStatus.queued ||
                          m.status == MessageStatus.sending)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            [
                              timeLabel(m.created),
                              if (m.edited) 'Edited',
                              if (own) status,
                              ...m.reactions.map((r) => r.emoji),
                            ].join(' · '),
                            style: type(
                              c,
                              11.5,
                              color: failed ? CupertinoColors.systemRed : sub,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
