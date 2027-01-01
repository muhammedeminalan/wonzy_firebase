import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:wonzy_firebase/src/auth/auth_platform.dart';
import 'package:wonzy_firebase/src/auth/fire_credential.dart';
import 'package:wonzy_firebase/src/auth/second_factor.dart';

/// An SMS that is on its way to a phone number.
final class PhoneVerification {
  /// Creates a verification, for example to return it from a fake in a test.
  PhoneVerification({
    required String this.verificationId,
    this.resendToken,
    Future<FireCredential?>? automatic,
  }) : automatic = automatic ?? Future.value(),
       _verified = null;

  PhoneVerification._verified(FireCredential this._verified)
    : verificationId = null,
      resendToken = null,
      automatic = Future.value(_verified);

  /// What the SDK calls this SMS, or `null` when Android has verified the
  /// number without one.
  final String? verificationId;

  /// Lets Android send another SMS to the same number. `null` elsewhere.
  final int? resendToken;

  /// The credential, when Android finds out about the SMS by itself. The user
  /// then does not have to type the code.
  ///
  /// Completes with `null` when that did not work within 30 seconds, and at
  /// once on other platforms. Never completes with an error.
  final Future<FireCredential?> automatic;

  final FireCredential? _verified;

  /// The credential for the [smsCode] that the user has typed.
  ///
  /// The server checks the code when the credential is used. When Android has
  /// verified the number without an SMS, [smsCode] is ignored.
  FireCredential withCode(String smsCode) => switch (verificationId) {
    final id? => FireCredential.native(
      PhoneAuthProvider.credential(verificationId: id, smsCode: smsCode),
    ),
    // One of the two is always there: see the constructors.
    null => _verified!,
  };
}

/// Turns the callbacks of `verifyPhoneNumber` into one future.
///
/// Completes when the SMS is sent or is not needed, and throws what the SDK
/// reports. The web works the same way: the SDK implements the method there
/// with an invisible reCAPTCHA.
///
/// Takes a [phoneNumber], or a [challenge] with one of its factors.
Future<PhoneVerification> verifyPhone(
  FirebaseAuth auth, {
  String? phoneNumber,
  SecondFactorChallenge? challenge,
  PhoneSecondFactor? factor,
  int? resendToken,
}) async {
  final sent = Completer<PhoneVerification>();
  // The SDK can report a failure before anybody waits for it below.
  sent.future.ignore();
  final automatic = Completer<FireCredential?>();
  void finish(FireCredential? credential) {
    if (!automatic.isCompleted) automatic.complete(credential);
  }

  await auth.verifyPhoneNumber(
    phoneNumber: phoneNumber,
    multiFactorInfo: factor?.nativeFactor,
    multiFactorSession: challenge?.nativeResolver.session,
    forceResendingToken: resendToken,
    codeSent: (verificationId, resendToken) {
      if (isWeb || defaultTargetPlatform != TargetPlatform.android) {
        finish(null);
      }
      if (sent.isCompleted) return;
      sent.complete(
        PhoneVerification(
          verificationId: verificationId,
          resendToken: resendToken,
          automatic: automatic.future,
        ),
      );
    },
    verificationCompleted: (native) {
      final credential = FireCredential.native(native);
      finish(credential);
      if (sent.isCompleted) return;
      sent.complete(PhoneVerification._verified(credential));
    },
    verificationFailed: (error) {
      finish(null);
      if (sent.isCompleted) return;
      // The SDK has no stack trace for it.
      sent.completeError(error, StackTrace.current);
    },
    codeAutoRetrievalTimeout: (_) => finish(null),
  );
  return sent.future;
}
