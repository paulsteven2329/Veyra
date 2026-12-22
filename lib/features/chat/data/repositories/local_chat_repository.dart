import 'package:veyra/features/chat/domain/repositories/chat_repository.dart';

import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:uuid/uuid.dart';

import 'package:veyra/core/database/local_database.dart';
import 'package:veyra/core/models/entities.dart';

const uuid = Uuid();
DateTime now() => DateTime.now().toUtc();

class LocalChatRepository implements ChatRepository {
  LocalChatRepository(
    this.db,
    this.settings, {
    this.step = const Duration(milliseconds: 420),
    this.attachments,
  });
  final LocalDatabase db;
  final AppSettings Function() settings;
  final Duration step;
  final Directory? attachments;
  bool disposed = false;
  @override
  Stream<List<ChatRoom>> watchRooms() =>
      db.watch('room').map((r) => r.map(ChatRoom.fromJson).toList());
  @override
  Stream<List<ChatMessage>> watchMessages(String roomId, {int limit = 40}) => db
      .watch('message', parent: roomId, limit: limit)
      .map((r) => r.map(ChatMessage.fromJson).toList());
  @override
  Stream<List<Contact>> get contacts =>
      db.watch('contact').map((r) => r.map(Contact.fromJson).toList());
  @override
  Future<String> create(String name, List<Contact> members) async {
    final room = ChatRoom(
      id: uuid.v4(),
      name: name,
      members: members.map((c) => c.id).toList(),
      type: members.length > 1
          ? ConversationType.group
          : ConversationType.personal,
      pinned: false,
      archived: false,
      muted: false,
      unread: 0,
      color: members.first.color,
      updated: now(),
      preview: 'Start a conversation',
    );
    await saveRoom(room);
    return room.id;
  }

  Future<void> saveRoom(ChatRoom r) =>
      db.put('room', r.id, r.toJson(), date: r.updated);
  @override
  Future<void> update(String id, ChatRoom Function(ChatRoom) change) =>
      db.transaction(() async {
        final row = await db.getOne('room', id);
        if (row != null) await saveRoom(change(ChatRoom.fromJson(row)));
      });
  Future<void> save(ChatMessage m) =>
      db.put('message', m.id, m.toJson(), parent: m.roomId, date: m.created);
  Future<void> _preview(String roomId) async {
    final rows = await db.rows('message', parent: roomId, limit: 1);
    final last = rows.isEmpty ? null : ChatMessage.fromJson(rows.first);
    await update(
      roomId,
      (r) => r.copyWith(
        preview: last?.body ?? 'Start a conversation',
        updated: last?.created,
      ),
    );
  }

  @override
  Future<void> edit(ChatMessage m) => db.transaction(() async {
    final row = await db.getOne('message', m.id);
    if (row == null) return;
    // A delivery update can arrive while a message menu is open.
    final latest = ChatMessage.fromJson(row);
    await save(
      m.edited && latest.body != m.body
          ? latest.copyWith(body: m.body, edited: true)
          : latest.copyWith(reactions: m.reactions),
    );
    await _preview(m.roomId);
  });
  Future<void> _unlink(ChatMessage m) async {
    final attachment = m.attachment;
    if (attachment == null || attachments == null) return;
    final file = File(p.join(attachments!.path, p.basename(attachment.path)));
    if (await file.exists()) await file.delete();
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    final removed = await db.transaction(() async {
      final row = await db.getOne('message', messageId);
      if (row == null) return null;
      final message = ChatMessage.fromJson(row);
      await db.remove('message', id: messageId);
      await _preview(message.roomId);
      return message;
    });
    if (removed != null) await _unlink(removed);
  }

  @override
  Future<void> deleteRoom(String id) async {
    final removed = await db.transaction(() async {
      final rows = await db.rows('message', parent: id);
      await db.remove('message', parent: id);
      await db.remove('room', id: id);
      return rows;
    });
    for (final row in removed) {
      await _unlink(ChatMessage.fromJson(row));
    }
  }

  @override
  Future<void> sendMessage(ChatMessage m) async {
    await db.transaction(() async {
      if (await db.getOne('room', m.roomId) == null) {
        throw StateError('Conversation removed');
      }
      await save(m);
      await _preview(m.roomId);
    });
    await _deliver(m, settings().failSend);
  }

  @override
  Future<void> retry(ChatMessage m) async {
    final queued = await db.transaction(() async {
      final row = await db.getOne('message', m.id);
      if (row == null) return false;
      final latest = ChatMessage.fromJson(row);
      if (latest.status != MessageStatus.failed) return false;
      await save(latest.copyWith(status: MessageStatus.queued));
      return true;
    });
    if (!queued) return;
    await _deliver(m, false);
  }

  Future<void> _deliver(ChatMessage original, bool fail) async {
    for (final status in [
      MessageStatus.sending,
      if (fail)
        MessageStatus.failed
      else ...[
        MessageStatus.sent,
        MessageStatus.delivered,
        if (settings().receipts) MessageStatus.read,
      ],
    ]) {
      await Future<void>.delayed(step);
      if (disposed) return;
      final exists = await db.transaction(() async {
        final data = await db.getOne('message', original.id);
        if (data == null) return false;
        await save(ChatMessage.fromJson(data).copyWith(status: status));
        return true;
      });
      if (!exists) return;
    }
    if (fail) return;
    await Future<void>.delayed(step * 2);
    if (disposed) return;
    await db.transaction(() async {
      final room = await db.getOne('room', original.roomId);
      if (room == null || await db.getOne('message', original.id) == null) {
        return;
      }
      final person = ChatRoom.fromJson(room).members.first;
      final m = makeMessage(
        original.roomId,
        'Thanks for the update. I’ll take a look!',
        author: person,
      );
      await save(m);
      await update(
        original.roomId,
        (r) => r.copyWith(
          updated: m.created,
          preview: m.body,
          unread: r.unread + 1,
        ),
      );
    });
  }
}

ChatMessage makeMessage(
  String room,
  String body, {
  String author = 'me',
  String reply = '',
  MessageType type = MessageType.text,
  MessageAttachment? attachment,
  DateTime? time,
}) => ChatMessage(
  id: uuid.v4(),
  roomId: room,
  author: author,
  body: body,
  created: time ?? now(),
  status: author == 'me' ? MessageStatus.queued : MessageStatus.read,
  type: type,
  reply: reply,
  attachment: attachment,
  reactions: [],
  edited: false,
);
