import 'package:firebase_auth/firebase_auth.dart';
import 'package:wonzy_firebase/src/auth/auth_error.dart';

/// A proof of who somebody is that the app holds already, such as a token from
/// the plugin of a provider.
///
/// It is a secret, and most of them work once and for a few minutes only. Do
/// not keep it.
final class FireCredential {
  /// Uses a credential of the SDK, for a provider without a constructor here.
  const FireCredential.native(this.nativeCredential);

  /// An email address and its password.
  ///
  /// To link them to a guest, who then keeps the account, or to prove again who
  /// is there. To sign in, `signInWithEmail` is shorter.
  FireCredential.email({required String email, required String password})
    : nativeCredential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );

  /// The [idToken] of a Google account, for example from the `google_sign_in`
  /// plugin.
  FireCredential.google({required String idToken, String? accessToken})
    : nativeCredential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: accessToken,
      );

  /// The [idToken] of an Apple account, for example from the
  /// `sign_in_with_apple` plugin.
  ///
  /// [rawNonce] is the random text whose SHA-256 hash the app has sent to
  /// Apple. It stops somebody else from using the token again.
  FireCredential.apple({required String idToken, required String rawNonce})
    // Not AppleAuthProvider.credential: Android does not know its type.
    : nativeCredential = OAuthProvider(
        'apple.com',
      ).credential(idToken: idToken, rawNonce: rawNonce);

  /// The credential of the SDK.
  final AuthCredential nativeCredential;

  /// The provider, for example `google.com`, `phone` or `password`.
  String get providerId => nativeCredential.providerId;

  /// Without the secret: it must not get into a log.
  @override
  String toString() => 'FireCredential($providerId)';
}

/// Somebody has confirmed without typing the code.
const emptyCode = AuthError(
  AuthErrorCode.invalidVerificationCode,
  message: 'The code is empty.',
);

/// What makes [credential] useless before the SDK sees it, or `null`.
///
/// Android answers an empty text with an error that says nothing.
AuthError? problemOf(FireCredential credential) =>
    switch (credential.nativeCredential) {
      PhoneAuthCredential(smsCode: '') => emptyCode,
      EmailAuthCredential(email: '') => const AuthError(
        AuthErrorCode.invalidEmail,
        message: 'The email is empty.',
      ),
      EmailAuthCredential(password: '') => const AuthError(
        AuthErrorCode.invalidCredentials,
        message: 'The password is empty.',
      ),
      _ => null,
    };
