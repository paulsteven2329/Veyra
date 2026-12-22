import 'package:veyra/features/auth/domain/repositories/auth_repository.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:veyra/core/database/local_database.dart';
import 'package:veyra/core/models/entities.dart';

class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this.db, this.preferences);
  final LocalDatabase db;
  final SharedPreferences preferences;
  @override
  bool get configured => false;
  @override
  bool get signedIn => preferences.getBool('demo-session') ?? false;
  @override
  Future<void> session(bool active) async {
    await preferences.setBool('demo-session', active);
  }

  @override
  Future<void> signInWithGoogle(String webClientId) async {
    throw StateError('Configure Supabase and Google sign-in to continue.');
  }

  @override
  Future<bool> signIn(String email, String password) async => false;

  @override
  Future<bool> signUp(
    String email,
    String password,
    String displayName,
  ) async => false;

  @override
  Future<void> recover(String email) async {}

  @override
  Future<void> signOut() => session(false);

  @override
  Stream<UserProfile> watchProfile() => db
      .watch('profile')
      .where((r) => r.isNotEmpty)
      .map((r) => UserProfile.fromJson(r.first));
  @override
  Future<void> profile(UserProfile profile) =>
      db.put('profile', profile.id, profile.toJson());
}
