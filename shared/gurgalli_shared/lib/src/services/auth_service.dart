import 'package:firebase_auth/firebase_auth.dart';

/// Sign-in for every app: phone number + OTP for the Customer, Wholesaler,
/// and Delivery Boy apps, and email + password for the Admin apps.
class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  /// Normalises an Indian mobile number typed by the user ("98765 43210",
  /// "098765 43210", "+91 98765 43210") to E.164 ("+919876543210"). Returns
  /// null if it is not a valid 10-digit Indian mobile number.
  static String? toIndianE164(String input) {
    var digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) return null;
    return '+91$digits';
  }

  /// Sends an OTP to [phoneNumber] (E.164). [onCodeSent] receives the
  /// verification id to pass to [verifyOtp]. On Android the SMS may be read
  /// automatically, in which case the user is signed in and
  /// [onAutoVerified] is called instead of waiting for manual entry.
  Future<void> sendOtp({
    required String phoneNumber,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(FirebaseAuthException error) onFailed,
    void Function(UserCredential credential)? onAutoVerified,
    int? resendToken,
    Duration timeout = const Duration(seconds: 60),
  }) {
    return _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: timeout,
      forceResendingToken: resendToken,
      verificationCompleted: (credential) async {
        final result = await _auth.signInWithCredential(credential);
        onAutoVerified?.call(result);
      },
      verificationFailed: onFailed,
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  Future<UserCredential> verifyOtp({
    required String verificationId,
    required String smsCode,
  }) {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
    return _auth.signInWithCredential(credential);
  }

  /// Email and password sign-in, used by the Admin apps.
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) => _auth.signInWithEmailAndPassword(email: email, password: password);

  /// Emails a link for choosing a new password.
  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  /// Whether the signed-in user carries the `admin` claim. The claim is
  /// set with the `set-admin` script; set [refresh] to pick up a claim
  /// given since the user signed in.
  Future<bool> isAdmin({bool refresh = false}) async {
    final user = _auth.currentUser;
    if (user == null) return false;
    final token = await user.getIdTokenResult(refresh);
    return token.claims?['admin'] == true;
  }

  Future<void> signOut() => _auth.signOut();
}
