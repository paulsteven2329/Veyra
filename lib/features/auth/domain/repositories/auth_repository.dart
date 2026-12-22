import 'package:veyra/core/models/entities.dart';

abstract interface class AuthRepository {
  bool get signedIn;
  bool get configured;
  Future<void> session(bool active);
  Future<void> signInWithGoogle(String webClientId);
  Future<bool> signIn(String email, String password);
  Future<bool> signUp(String email, String password, String displayName);
  Future<void> recover(String email);
  Future<void> signOut();
  Stream<UserProfile> watchProfile();
  Future<void> profile(UserProfile profile);
}
