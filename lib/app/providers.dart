import 'package:veyra/features/auth/domain/repositories/auth_repository.dart';
import 'package:veyra/features/auth/data/repositories/mock_auth_repository.dart';
import 'package:veyra/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:veyra/features/chat/domain/repositories/chat_repository.dart';

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:veyra/core/database/local_database.dart';
import 'package:veyra/core/database/seed.dart';
import 'package:veyra/core/models/entities.dart';
import 'package:veyra/features/chat/data/repositories/local_chat_repository.dart';
import 'package:veyra/features/chat/data/repositories/supabase_chat_repository.dart';
import 'package:veyra/features/settings/data/repositories/local_settings_repository.dart';

final databaseProvider = Provider<LocalDatabase>(
  (ref) => throw StateError('Database missing'),
);
final directoryProvider = Provider<Directory>(
  (ref) => throw StateError('Directory missing'),
);
final preferencesProvider = Provider<SharedPreferences>(
  (ref) => throw StateError('Preferences missing'),
);
final supabaseClientProvider = Provider<SupabaseClient?>((ref) => null);
final googleWebClientIdProvider = Provider<String>(
  (ref) => const String.fromEnvironment('GOOGLE_WEB_CLIENT_ID'),
);
final supabaseChatRepositoryProvider = Provider<SupabaseChatRepository?>((ref) {
  ref.watch(sessionProvider);
  final client = ref.watch(supabaseClientProvider);
  final preferences = ref.watch(preferencesProvider);
  if (client == null ||
      client.auth.currentSession == null ||
      (preferences.getBool('demo-session') ?? false)) {
    return null;
  }
  final repository = SupabaseChatRepository(client, preferences);
  ref.onDispose(repository.changes.close);

  return repository;
});
final discoverableUsersProvider = StreamProvider<List<DiscoverableUser>>((ref) {
  final repository = ref.watch(supabaseChatRepositoryProvider);
  return repository?.watchDiscoverableUsers() ?? const Stream.empty();
});
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client != null) {
    return SupabaseAuthRepository(
      client,
      ref.watch(databaseProvider),
      ref.watch(preferencesProvider),
      ref.watch(directoryProvider),
    );
  }
  return MockAuthRepository(
    ref.watch(databaseProvider),
    ref.watch(preferencesProvider),
  );
});
final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => LocalSettingsRepository(ref.watch(preferencesProvider)),
);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(settingsRepositoryProvider).load();
  Future<void> save(AppSettings s) async {
    await ref.read(settingsRepositoryProvider).save(s);
    state = s;
  }
}

class SessionController extends Notifier<bool> {
  @override
  bool build() => ref.watch(authRepositoryProvider).signedIn;
  Future<void> setActive(bool value) async {
    final auth = ref.read(authRepositoryProvider);
    if (value) {
      await seed(ref.read(databaseProvider), ref.read(directoryProvider));
      await auth.session(true);
    } else {
      await auth.signOut();
    }
    state = value;
  }

  Future<void> refresh() async {
    state = ref.read(authRepositoryProvider).signedIn;
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);
final appThemeProvider = Provider(
  (ref) => ref.watch(settingsProvider.select((s) => s.appearance)),
);
final sessionProvider = NotifierProvider<SessionController, bool>(
  SessionController.new,
);
final profileProvider = StreamProvider(
  (ref) => ref.watch(authRepositoryProvider).watchProfile(),
);
final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  final remote = ref.watch(supabaseChatRepositoryProvider);
  if (remote != null) return remote;
  final repo = LocalChatRepository(
    ref.watch(databaseProvider),
    () => ref.read(settingsProvider),
    attachments: Directory(
      "${ref.watch(directoryProvider).parent.path}/attachments",
    ),
  );
  ref.onDispose(() => repo.disposed = true);
  return repo;
});
final chatRoomsProvider = StreamProvider(
  (ref) => ref.watch(chatRepositoryProvider).watchRooms(),
);
final chatMessagesProvider = StreamProvider.autoDispose
    .family<List<ChatMessage>, (String, int)>(
      (ref, key) => ref
          .watch(chatRepositoryProvider)
          .watchMessages(key.$1, limit: key.$2),
    );
final contactsProvider = StreamProvider(
  (ref) => ref.watch(chatRepositoryProvider).contacts,
);
