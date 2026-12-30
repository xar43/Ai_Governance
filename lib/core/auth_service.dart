import 'package:firebase_auth/firebase_auth.dart';

/// Firebase Authentication Service
/// Phone OTP aur Email Magic Link dono support karta hai
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Current user getter
  User? get currentUser => _auth.currentUser;

  // Auth state stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // ============================================================
  // PHONE OTP LOGIN
  // ============================================================

  /// Phone number par OTP bhejta hai
  /// [phoneNumber] = +91XXXXXXXXXX format mein hona chahiye
  Future<void> sendPhoneOtp({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(String error) onError,
    required void Function(PhoneAuthCredential credential) onAutoVerified,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) {
        // Android par auto-verify ho jata hai
        onAutoVerified(credential);
      },
      verificationFailed: (FirebaseAuthException e) {
        if (e.code == 'invalid-phone-number') {
          onError('Phone number galat hai. +91XXXXXXXXXX format use karein.');
        } else if (e.code == 'too-many-requests') {
          onError('Bahut zyada requests. Kuch der baad try karein.');
        } else {
          onError(e.message ?? 'OTP bhejne mein error aaya.');
        }
      },
      codeSent: (String verificationId, int? resendToken) {
        onCodeSent(verificationId);
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        // Auto-retrieval timeout
      },
    );
  }

  /// Phone OTP verify karke login karta hai
  Future<UserCredential?> verifyPhoneOtp({
    required String verificationId,
    required String otp,
  }) async {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: otp,
    );
    return await _auth.signInWithCredential(credential);
  }

  /// Phone credential se directly login (auto-verify ke liye)
  Future<UserCredential?> signInWithPhoneCredential(
    PhoneAuthCredential credential,
  ) async {
    return await _auth.signInWithCredential(credential);
  }

  // ============================================================
  // EMAIL OTP LOGIN (Email Link / Magic Link)
  // ============================================================

  /// Email par magic link bhejta hai
  Future<void> sendEmailLink({
    required String email,
    required void Function() onSuccess,
    required void Function(String error) onError,
  }) async {
    final actionCodeSettings = ActionCodeSettings(
      // Ye URL aapke Firebase project mein configure hona chahiye
      url: 'https://aigovern-d22dc.firebaseapp.com/finishSignIn',
      handleCodeInApp: true,
      androidPackageName: 'com.example.ai_govern',
      androidInstallApp: true,
      androidMinimumVersion: '21',
      iOSBundleId: 'com.example.aiGovern',
    );

    try {
      await _auth.sendSignInLinkToEmail(
        email: email,
        actionCodeSettings: actionCodeSettings,
      );
      onSuccess();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'invalid-email') {
        onError('Email address galat hai.');
      } else {
        onError(e.message ?? 'Email bhejne mein error aaya.');
      }
    }
  }

  // ============================================================
  // SIGN OUT
  // ============================================================

  Future<void> signOut() async {
    await _auth.signOut();
  }
}
