import 'dart:io';

import 'package:veyra/core/models/entities.dart';
import 'package:veyra/features/chat/data/repositories/local_chat_repository.dart';
import 'package:veyra/core/database/local_database.dart';

const demoNames = [
  'Maya Chen',
  'Studio Circle',
  'Eli Brooks',
  'Noor Patel',
  'Weekend Club',
  'Sofia Reyes',
  'Jon Bell',
];
const previews = [
  'The light in the studio was perfect this morning.',
  'I’ve added my notes from the design review.',
  'Coffee at our usual spot tomorrow?',
  'Sent over the reading list!',
  'Saturday works for me. See you at the trailhead.',
  'That sounds lovely. Count me in.',
  'Thanks for the recommendation.',
];
Future<void> seed(LocalDatabase db, Directory vault) async {
  if (await db.getOne('meta', 'seed') != null) return;
  await vault.create(recursive: true);
  final roomIds = <String>[];
  final messageIds = <String>[];
  final contactIds = <String>[];
  String? profileId;
  await db.transaction(() async {
    final profile = UserProfile(
      id: uuid.v4(),
      name: 'Alex Morgan',
      username: 'alexmorgan',
      picture: '',
    );
    profileId = profile.id;
    await db.put('profile', profile.id, profile.toJson());
    final people = <Contact>[];
    for (final (i, name) in [
      'Maya Chen',
      'Eli Brooks',
      'Noor Patel',
      'Sofia Reyes',
      'Jon Bell',
    ].indexed) {
      final c = Contact(
        id: uuid.v4(),
        name: name,
        detail: [
          'Illustration',
          'Photography',
          'Research',
          'Design',
          'Writing',
        ][i],
        color: i,
      );
      people.add(c);
      contactIds.add(c.id);
      await db.put('contact', c.id, c.toJson());
    }
    for (final (i, name) in demoNames.indexed) {
      final members = people.where((c) => c.name == name).toList();
      final group = members.isEmpty;
      if (group) members.addAll(people.take(3));
      final date = now().subtract(
        Duration(minutes: [9, 28, 61, 144, 1240, 2800, 4820][i]),
      );
      final room = ChatRoom(
        id: uuid.v4(),
        name: name,
        members: members.map((c) => c.id).toList(),
        type: group ? ConversationType.group : ConversationType.personal,
        pinned: i < 2,
        archived: i == 6,
        muted: i == 4,
        unread: [2, 3, 0, 1, 0, 0, 0][i],
        color: i,
        updated: date,
        preview: previews[i],
      );
      roomIds.add(room.id);
      await db.put('room', room.id, room.toJson(), date: date);
      for (final (index, body) in [
        'Hey! How’s your week going?',
        'Pretty well, thanks for asking.',
        previews[i],
      ].indexed) {
        final m = makeMessage(
          room.id,
          body,
          author: index == 1 ? 'me' : members.first.id,
          time: date.subtract(Duration(minutes: 2 - index)),
        ).copyWith(status: MessageStatus.read);
        messageIds.add(m.id);
        await db.put('message', m.id, m.toJson(), date: m.created);
      }
    }
    await db.put('meta', 'seed', {
      'version': 2,
      'room_ids': roomIds,
      'message_ids': messageIds,
      'contact_ids': contactIds,
      'profile_id': profileId,
    });
  });
}

Future<void> clearDemoSeed(LocalDatabase db, Directory vault) async {
  final marker = await db.getOne('meta', 'seed');
  if (marker == null) return;

  await db.transaction(() async {
    final roomIds = (marker['room_ids'] as List<dynamic>? ?? []).cast<String>();
    final messageIds = (marker['message_ids'] as List<dynamic>? ?? [])
        .cast<String>();
    final contactIds = (marker['contact_ids'] as List<dynamic>? ?? [])
        .cast<String>();
    final rooms = await db.rows('room');
    for (final row in rooms) {
      final room = ChatRoom.fromJson(row);
      if (roomIds.contains(room.id) ||
          (marker['version'] == 1 && demoNames.contains(room.name))) {
        if (messageIds.isEmpty) await db.remove('message', parent: room.id);
        await db.remove('room', id: room.id);
      }
    }
    for (final id in messageIds) {
      await db.remove('message', id: id);
    }
    if (contactIds.isNotEmpty) {
      for (final id in contactIds) {
        await db.remove('contact', id: id);
      }
    } else if (marker['version'] == 1) {
      final contacts = await db.rows('contact');
      for (final row in contacts) {
        if ([
          'Maya Chen',
          'Eli Brooks',
          'Noor Patel',
          'Sofia Reyes',
          'Jon Bell',
        ].contains(Contact.fromJson(row).name)) {
          await db.remove('contact', id: row['id'] as String);
        }
      }
    }

    final profiles = await db.rows('profile');
    for (final row in profiles) {
      final profile = UserProfile.fromJson(row);
      if (profile.id == marker['profile_id'] ||
          (marker['version'] == 1 &&
              profile.name == 'Alex Morgan' &&
              profile.username == 'alexmorgan')) {
        await db.remove('profile', id: profile.id);
      }
    }
    await db.remove('meta', id: 'seed');
  });
}
