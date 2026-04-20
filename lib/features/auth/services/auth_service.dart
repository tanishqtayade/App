import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  AuthService({FirebaseAuth? firebaseAuth})
      : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _firebaseAuth;
  String? verificationId;

  Future<void> verifyPhoneNumber(String phoneNumber) async {
    print('Starting phone verification for: $phoneNumber');

    try {
      await _firebaseAuth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        verificationCompleted: (PhoneAuthCredential credential) async {
          print('Auto verification completed for: $phoneNumber');
          try {
            await _firebaseAuth.signInWithCredential(credential);
            print('Signed in automatically with phone credential.');
          } catch (error) {
            print('Auto sign-in failed: $error');
          }
        },
        verificationFailed: (FirebaseAuthException error) {
          print('Phone verification failed: ${error.code} - ${error.message}');
        },
        codeSent: (String verificationId, int? resendToken) {
          this.verificationId = verificationId;
          print('Code sent. verificationId stored. resendToken: $resendToken');
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          this.verificationId = verificationId;
          print('Auto retrieval timeout. verificationId refreshed.');
        },
      );
    } catch (error) {
      print('Unexpected error during phone verification: $error');
    }
  }

  Future<UserCredential?> verifyOTP(String verificationId, String smsCode) async {
    print('Verifying OTP for verificationId: $verificationId');

    try {
      final PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );

      final UserCredential userCredential = await _firebaseAuth
          .signInWithCredential(credential);

      print('OTP verified successfully. User signed in: ${userCredential.user?.uid}');
      return userCredential;
    } on FirebaseAuthException catch (error) {
      print('OTP verification failed: ${error.code} - ${error.message}');
      return null;
    } catch (error) {
      print('Unexpected error while verifying OTP: $error');
      return null;
    }
  }
}
