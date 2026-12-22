import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/browser/auth_feedback.dart';

void main() {
  test('token error categories contain no raw Google or Supabase data', () {
    for (final (error, expected) in [
      ('Unacceptable audience in id_token: secret', 'client ID'),
      (
        'Passed nonce and nonce in id_token should either both exist or not.',
        'verification',
      ),
      ('Nonces mismatch', 'verification'),
      ('Bad ID token', 'verify'),
      ('secret', 'Response'),
    ]) {
      final result = webAuthFeedback(error, null);
      expect(result, contains(expected));
      expect(result, isNot(contains('secret')));
    }
    expect(webAuthFeedback('secret', 'captcha_failed'), contains('CAPTCHA'));
  });
}
