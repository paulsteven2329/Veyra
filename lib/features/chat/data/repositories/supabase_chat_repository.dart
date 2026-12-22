import 'package:shared_preferences/shared_preferences.dart';

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:veyra/core/models/entities.dart';
import 'package:veyra/core/models/connection_match.dart';
import 'package:veyra/features/chat/domain/repositories/chat_repository.dart';

enum UserConnectionStatus { none, outgoing, incoming, connected }

class DiscoverableUser {
  const DiscoverableUser({
    required this.id,
    required this.name,
    required this.username,
    required this.picture,
    required this.connectionState,
    required this.connectionId,
    this.match = const ConnectionMatch(),
  });
  final String id;
  final String name;
  final String username;
  final String picture;
  final UserConnectionStatus connectionState;
  final String? connectionId;
  final ConnectionMatch match;
  Contact get contact => Contact(
    id: id,
    name: name,
    detail: username,
    color: id.hashCode.abs() % 8,
  );
}

class SupabaseChatRepository implements ChatRepository {
  SupabaseChatRepository(this.client, this.prefs);
  final SharedPreferences prefs;
  final changes = StreamController<void>.broadcast();
  final latest = <String, ChatRoom>{};
  final lastIncoming = <String, int>{};
  String _key(String id, String option) => 'rooms/$me/$id/$option';
  final SupabaseClient client;
  String get me => client.auth.currentUser!.id;
  Future<dynamic> workGroup(String actor, Map<String, dynamic> params) async {
    if (actor != client.auth.currentUser?.id) {
      throw StateError('Account changed');
    }
    final value = await client.rpc('work_group', params: params);
    if (actor != client.auth.currentUser?.id) {
      throw StateError('Account changed');
    }
    return value;
  }

  Future<void> mute(String target, bool enabled) async {
    final q = client.from('chat_mutes');
    if (enabled) {
      await q.upsert({'user_id': me, 'target': target});
    } else {
      await q.delete().eq('user_id', me).eq('target', target);
    }
  }

  Stream<List<DiscoverableUser>> watchDiscoverableUsers() =>
      Stream<List<DiscoverableUser>>.multi((sink) {
        var profiles = <Map<String, dynamic>>[];
        var requests = <Map<String, dynamic>>[];

        void emit() {
          final me = client.auth.currentUser?.id;
          final entries = <DiscoverableUser>[];
          for (final profile in profiles) {
            final id = profile['id'] as String;
            if (id == me) continue;
            final request = requests.where((row) {
              final pair = [row['requester_id'], row['recipient_id']];
              return pair.contains(me) && pair.contains(id);
            }).firstOrNull;
            final state = switch (request?['status']) {
              'accepted' => UserConnectionStatus.connected,
              'pending' when request?['requester_id'] == me =>
                UserConnectionStatus.outgoing,
              'pending' => UserConnectionStatus.incoming,
              _ => UserConnectionStatus.none,
            };

            entries.add(
              DiscoverableUser(
                id: id,
                name: profile['display_name'] as String? ?? 'Veyra user',
                username: profile['username'] as String? ?? '',
                picture: profile['avatar_path'] as String? ?? '',
                connectionState: state,
                match: state == UserConnectionStatus.connected
                    ? ConnectionMatch(
                        accepted: DateTime.tryParse(
                          request?['accepted_at'] as String? ?? '',
                        )?.toLocal(),
                      )
                    : const ConnectionMatch(),
                connectionId: request?['id'] as String?,
              ),
            );
          }
          entries.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
          sink.add(entries);
        }

        final profileSub = client
            .from('profiles')
            .stream(primaryKey: ['id'])
            .listen((rows) {
              profiles = rows;
              emit();
            }, onError: sink.addError);
        final requestSub = client
            .from('connection_requests')
            .stream(primaryKey: ['id'])
            .listen((rows) {
              requests = rows;
              emit();
            }, onError: sink.addError);
        sink.onCancel = () async {
          await profileSub.cancel();
          await requestSub.cancel();
        };
      });

  Future<void> requestConnection(String userId) async {
    final me = _requireUser();
    final existing = await client
        .from('connection_requests')
        .select('id,status')
        .or(
          'and(requester_id.eq.$me,recipient_id.eq.$userId),and(requester_id.eq.$userId,recipient_id.eq.$me)',
        )
        .maybeSingle();
    if (existing?['status'] == 'disconnected') {
      await client
          .from('connection_requests')
          .update({
            'status': 'pending',
            'requester_id': me,
            'recipient_id': userId,
            'created_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', existing!['id']);
      return;
    }
    if (existing != null) return;
    await client.from('connection_requests').insert({
      'requester_id': me,
      'recipient_id': userId,
    });
  }

  Future<void> disconnect(String requestId) async {
    await client
        .from('connection_requests')
        .update({'status': 'disconnected'})
        .eq('id', requestId);
  }

  Future<void> acceptConnection(String requestId) async {
    await client
        .from('connection_requests')
        .update({'status': 'accepted'})
        .eq('id', requestId);
  }

  Future<String> openConnection(String requestId) async {
    final row = await client
        .from('connection_requests')
        .select('id,status')
        .eq('id', requestId)
        .maybeSingle();
    if (row == null || row['status'] != 'accepted') {
      throw StateError('Accept the connection request before chatting.');
    }
    return requestId;
  }

  String _requireUser() =>
      client.auth.currentUser?.id ?? (throw StateError('Sign in to continue.'));

  @override
  Stream<List<ChatRoom>> watchRooms() => Stream<List<ChatRoom>>.multi((sink) {
    var requests = <Map<String, dynamic>>[];
    var messages = <Map<String, dynamic>>[];
    var profiles = <Map<String, dynamic>>[];
    Future<void> emit() async {
      final me = client.auth.currentUser?.id;
      if (me == null) return;
      final out = <ChatRoom>[];
      for (final request in requests.where((r) => r['status'] == 'accepted')) {
        final peerId = request['requester_id'] == me
            ? request['recipient_id'] as String
            : request['requester_id'] as String;
        final profile = profiles.where((p) => p['id'] == peerId).firstOrNull;
        final thread =
            messages.where((m) => m['connection_id'] == request['id']).toList()
              ..sort(
                (a, b) => (b['created_at'] as String).compareTo(
                  a['created_at'] as String,
                ),
              );
        final last = thread.firstOrNull;
        final id = request['id'] as String;
        final incoming = thread
            .where((m) => m['sender_id'] != me)
            .map((m) => DateTime.parse(m['created_at']).microsecondsSinceEpoch);
        final seen = prefs.getInt(_key(id, 'seen')) ?? 0;
        lastIncoming[id] = incoming.firstOrNull ?? 0;
        final name = profile?['display_name'] as String? ?? 'Veyra user';
        out.add(
          ChatRoom(
            id: request['id'] as String,
            name: name,
            members: [
              request['requester_id'] as String,
              request['recipient_id'] as String,
            ],
            type: ConversationType.personal,
            pinned: prefs.getBool(_key(id, 'pin')) ?? false,
            archived: false,
            muted: false,
            unread: incoming.where((stamp) => stamp > seen).length,
            color: peerId.hashCode.abs() % 8,
            updated:
                DateTime.tryParse(last?['created_at'] as String? ?? '')
                    ?.toUtc() ??
                DateTime.parse(request['created_at'] as String).toUtc(),
            preview:
                last?['body'] as String? ?? 'You are connected. Say hello!',
          ),
        );
      }
      out.sort((a, b) => b.updated.compareTo(a.updated));
      latest
        ..clear()
        ..addEntries(out.map((r) => MapEntry(r.id, r)));
      sink.add(out);
    }

    final local = changes.stream.listen((_) => emit());
    final a = client
        .from('connection_requests')
        .stream(primaryKey: ['id'])
        .listen((v) {
          requests = v;
          unawaited(emit());
        }, onError: sink.addError);
    final b = client.from('direct_messages').stream(primaryKey: ['id']).listen((
      v,
    ) {
      messages = v;
      unawaited(emit());
    }, onError: sink.addError);
    final c = client.from('profiles').stream(primaryKey: ['id']).listen((v) {
      profiles = v;
      unawaited(emit());
    }, onError: sink.addError);
    sink.onCancel = () async {
      await local.cancel();
      await a.cancel();
      await b.cancel();
      await c.cancel();
    };
  });

  @override
  Stream<List<ChatMessage>> watchMessages(String roomId, {int limit = 40}) =>
      client
          .from('direct_messages')
          .stream(primaryKey: ['id'])
          .eq('connection_id', roomId)
          .order('created_at', ascending: false)
          .limit(limit)
          .map((rows) {
            final me = client.auth.currentUser?.id;
            final selected = rows.length > limit
                ? rows.take(limit).toList()
                : rows;
            return selected.map((row) => _messageFromRow(row, me)).toList();
          });

  ChatMessage _messageFromRow(Map<String, dynamic> row, String? me) =>
      ChatMessage(
        id: row['id'] as String,
        roomId: row['connection_id'] as String,
        author: row['sender_id'] == me ? 'me' : row['sender_id'] as String,
        body: row['body'] as String,
        created: DateTime.parse(row['created_at'] as String).toUtc(),
        status: MessageStatus.sent,
        type: MessageType.text,
        reply: '',
        attachment: null,
        reactions: const [],
        edited: row['edited'] as bool? ?? false,
      );

  @override
  Stream<List<Contact>> get contacts => Stream<List<Contact>>.multi((sink) {
    final connectionSub = client
        .from('connection_requests')
        .stream(primaryKey: ['id'])
        .listen((requests) async {
          final me = client.auth.currentUser?.id;
          final ids = requests
              .where((r) => r['status'] == 'accepted')
              .map(
                (r) => r['requester_id'] == me
                    ? r['recipient_id']
                    : r['requester_id'],
              )
              .toSet();
          if (ids.isEmpty) {
            sink.add([]);
            return;
          }
          final profiles = await client
              .from('profiles')
              .select('id,username,display_name')
              .inFilter('id', ids.toList());
          sink.add(
            (profiles as List)
                .map(
                  (p) => Contact(
                    id: p['id'] as String,
                    name: p['display_name'] as String? ?? 'Veyra user',
                    detail: p['username'] as String? ?? '',
                    color: (p['id'] as String).hashCode.abs() % 8,
                  ),
                )
                .toList(),
          );
        }, onError: sink.addError);
    sink.onCancel = connectionSub.cancel;
  });

  @override
  Future<String> create(String name, List<Contact> members) async {
    if (members.length != 1) {
      throw StateError('Live group chat is not available yet.');
    }
    final me = _requireUser();
    final rows = await client
        .from('connection_requests')
        .select('id,requester_id,recipient_id,status')
        .eq('status', 'accepted');
    final row = (rows as List)
        .where(
          (r) =>
              [r['requester_id'], r['recipient_id']].contains(me) &&
              [
                r['requester_id'],
                r['recipient_id'],
              ].contains(members.single.id),
        )
        .firstOrNull;
    if (row == null) {
      throw StateError('Connect and accept this user before chatting.');
    }
    return row['id'] as String;
  }

  @override
  Future<void> update(String id, ChatRoom Function(ChatRoom) change) async {
    final prior = latest[id];
    if (prior == null || client.auth.currentUser == null) return;
    final next = change(prior);
    if (prior.pinned != next.pinned) {
      await prefs.setBool(_key(id, 'pin'), next.pinned);
    }
    if (prior.unread > 0 && next.unread == 0) {
      await prefs.setInt(_key(id, 'seen'), lastIncoming[id] ?? 0);
    }
    if (!changes.isClosed) changes.add(null);
  }

  @override
  Future<void> sendMessage(ChatMessage message) async {
    final me = _requireUser();
    await client.from('direct_messages').insert({
      'id': message.id,
      'connection_id': message.roomId,
      'sender_id': me,
      'body': message.body,
    });
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    await client.from('direct_messages').delete().eq('id', messageId);
  }

  @override
  Future<void> edit(ChatMessage message) async {
    await client
        .from('direct_messages')
        .update({'body': message.body, 'edited': message.edited})
        .eq('id', message.id);
  }

  @override
  Future<void> retry(ChatMessage message) => sendMessage(message);

  @override
  Future<void> deleteRoom(String id) async {}
}
