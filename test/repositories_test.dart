import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veyra/app/providers.dart';
import 'package:veyra/core/database/local_database.dart';
import 'package:veyra/core/database/seed.dart';
import 'package:veyra/core/models/entities.dart';
import 'package:veyra/features/chat/data/repositories/local_chat_repository.dart';
import 'package:veyra/features/settings/data/repositories/local_settings_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LocalDatabase db;
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('veyra-test');
    db = LocalDatabase(NativeDatabase(File('${dir.path}/demo.sqlite')));
    await seed(db, dir);
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });
  test('Message transitions, simulated reply, failure and retry', () async {
    var fail = false;
    final repo = LocalChatRepository(
      db,
      () => defaults.copyWith(failSend: fail),
      step: const Duration(milliseconds: 15),
    );
    final room = (await repo.watchRooms().first).first;
    final m = makeMessage(room.id, 'Testing local delivery');
    final seen = <MessageStatus>{};
    final sub = repo.watchMessages(room.id).listen((rows) {
      for (final v in rows.where((v) => v.id == m.id)) {
        seen.add(v.status);
      }
    });
    await repo.sendMessage(m);
    expect(
      seen,
      containsAll([
        MessageStatus.queued,
        MessageStatus.sending,
        MessageStatus.sent,
        MessageStatus.delivered,
        MessageStatus.read,
      ]),
    );
    await sub.cancel();
    fail = true;
    final f = makeMessage(room.id, 'Retry example');
    await repo.sendMessage(f);
    expect((await db.getOne('message', f.id))!['status'], 'failed');
    await repo.retry(f);
    expect((await db.getOne('message', f.id))!['status'], 'read');
  });
  test('Riverpod session and settings persist between containers', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ProviderContainer container() => ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        directoryProvider.overrideWithValue(dir),
        preferencesProvider.overrideWithValue(prefs),
      ],
    );
    final first = container();
    await first.read(sessionProvider.notifier).setActive(true);
    await first
        .read(settingsProvider.notifier)
        .save(defaults.copyWith(appearance: 'Dark'));
    first.dispose();
    final second = container();
    expect(second.read(sessionProvider), true);
    expect(second.read(appThemeProvider), 'Dark');
    second.dispose();
  });
}
