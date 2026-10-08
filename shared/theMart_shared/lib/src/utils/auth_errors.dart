import 'package:firebase_auth/firebase_auth.dart';

/// A message the user can act on, for a sign-in failure.
String authErrorMessage(Object error) {
  if (error is! FirebaseAuthException) {
    return 'Something went wrong. Please try again.';
  }
  return switch (error.code) {
    'invalid-phone-number' => 'That mobile number is not valid.',
    'invalid-verification-code' =>
      'That code is not correct. Check it and try again.',
    'session-expired' ||
    'code-expired' => 'That code has expired. Request a new one.',
    'too-many-requests' =>
      'Too many attempts. Please wait a while and try again.',
    'quota-exceeded' =>
      'We cannot send codes right now. Please try again later.',
    'invalid-email' => 'That email address is not valid.',
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'The email or password is not correct.',
    'network-request-failed' =>
      'No internet connection. Check your network and try again.',
    'user-disabled' =>
      'This account has been disabled. Please contact support.',
    _ => 'We could not verify your number. Please try again.',
  };
}
