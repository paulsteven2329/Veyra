/// Only show actionable categories. Provider errors can contain account data.
String webAuthFeedback(String message, String? code) {
  final detail = '$message $code'.toLowerCase();
  if (detail.contains('audience')) {
    return 'Supabase rejected the Google client ID. Check that the Web client ID in .env is included under Supabase Authentication → Google → Client IDs.';
  }
  if (detail.contains('nonce')) {
    return 'Google sign-in verification did not match. Save temporary work, reload this tab and sign in again.';
  }
  if (detail.contains('captcha')) {
    return 'Supabase requires CAPTCHA. The web login needs a CAPTCHA integration.';
  }
  if (detail.contains('disabled') || detail.contains('not enabled')) {
    return 'Sign-in is disabled for this provider or account. Check Supabase Authentication settings.';
  }
  if (detail.contains('bad id token') || detail.contains('invalid id token')) {
    return 'Supabase could not verify the Google ID token. Retry sign-in and check the Supabase Auth logs if this continues.';
  }
  if (detail.contains('rate_limit')) {
    return 'Too many sign-in attempts. Wait a few minutes before retrying.';
  }
  return 'Supabase rejected sign-in. Check the error description in the token request’s Response tab or in Supabase Auth logs.';
}
