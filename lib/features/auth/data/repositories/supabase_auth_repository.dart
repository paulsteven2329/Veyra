import 'package:google_sign_in/google_sign_in.dart';

import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:veyra/core/database/local_database.dart';
import 'package:veyra/core/database/seed.dart';
import 'package:veyra/core/models/entities.dart';
import 'package:veyra/features/auth/domain/repositories/auth_repository.dart';

Future<void>? _googleReady;
Future<void> initializeGoogle(String webClientId) => _googleReady ??=
    GoogleSignIn.instance.initialize(serverClientId: webClientId);

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(
    this.client,
    this.db,
    this.preferences,
    this.vaultDirectory,
  );

  final SupabaseClient client;
  final LocalDatabase db;
  final SharedPreferences preferences;
  final Directory vaultDirectory;

  @override
  bool get configured => true;

  @override
  bool get signedIn =>
      client.auth.currentSession != null ||
      (preferences.getBool('demo-session') ?? false);

  @override
  Future<void> session(bool active) async {
    await preferences.setBool('demo-session', active);
  }

  @override
  Future<void> signInWithGoogle(String webClientId) async {
    if (webClientId.isEmpty) {
      throw const AuthException(
        'Google sign-in is not configured. Add GOOGLE_WEB_CLIENT_ID to .env.',
      );
    }
    final google = GoogleSignIn.instance;
    await initializeGoogle(webClientId);
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthException(
        'Google did not return an ID token. Check the Web client ID.',
      );
    }
    await client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
    await preferences.setBool('demo-session', false);
    await clearDemoSeed(db, vaultDirectory);
    await _ensureProfile();
  }

  @override
  Future<bool> signIn(String email, String password) async {
    await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    await preferences.setBool('demo-session', false);
    await _ensureProfile();
    return true;
  }

  @override
  Future<bool> signUp(String email, String password, String displayName) async {
    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'display_name': displayName.trim()},
      emailRedirectTo: 'veyra://demo/auth-callback',
    );
    final user = response.user;
    if (user == null) {
      throw const AuthException('Could not create the account.');
    }
    await _saveProfile(user, displayName);
    await preferences.setBool('demo-session', false);
    return response.session != null;
  }

  @override
  Future<void> recover(String email) async {
    await client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: 'veyra://demo/auth-callback',
    );
  }

  @override
  Future<void> signOut() async {
    await client.auth.signOut();
    await preferences.setBool('demo-session', false);
  }

  @override
  Stream<UserProfile> watchProfile() => db
      .watch('profile')
      .map(
        (rows) => rows
            .where(
              (r) =>
                  client.auth.currentUser == null ||
                  r['id'] == client.auth.currentUser!.id,
            )
            .toList(),
      )
      .where((rows) => rows.isNotEmpty)
      .map((rows) => UserProfile.fromJson(rows.first));

  @override
  Future<void> profile(UserProfile profile) async {
    await db.put('profile', profile.id, profile.toJson());
    final user = client.auth.currentUser;
    if (user != null && user.id == profile.id) {
      await client.from('profiles').upsert({
        'id': profile.id,
        'username': profile.username,
        'display_name': profile.name,
        'avatar_path': profile.picture.isEmpty ? null : profile.picture,
        'bio': profile.bio,
      });
    }
  }

  Future<void> _ensureProfile() async {
    final user = client.auth.currentUser;
    if (user == null) return;
    final response = await client
        .from('profiles')
        .select('id, username, display_name, avatar_path, bio')
        .eq('id', user.id)
        .maybeSingle();
    final displayName =
        (response?['display_name'] as String?) ??
        (user.userMetadata?['display_name'] as String?) ??
        (user.email?.split('@').first ?? 'Veyra user');
    final username =
        (response?['username'] as String?) ??
        user.email?.split('@').first ??
        '';
    final avatar = (response?['avatar_path'] as String?) ?? '';
    final profile = UserProfile(
      id: user.id,
      name: displayName,
      username: username,
      picture: avatar,
      bio: response?['bio'] as String? ?? '',
    );
    await this.profile(profile);
  }

  Future<void> _saveProfile(User user, String displayName) async {
    final username = user.email?.split('@').first ?? '';
    await db.put(
      'profile',
      user.id,
      UserProfile(
        id: user.id,
        name: displayName.trim(),
        username: username,
        picture: '',
      ).toJson(),
    );
    if (user.emailConfirmedAt != null) {
      await profile(
        UserProfile(
          id: user.id,
          name: displayName.trim(),
          username: username,
          picture: '',
        ),
      );
    }
  }
}
