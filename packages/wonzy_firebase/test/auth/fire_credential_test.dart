import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';
import 'package:wonzy_firebase/src/auth/fire_credential.dart' show problemOf;

void main() {
  test('google holds both tokens', () {
    final credential = FireCredential.google(idToken: 'id', accessToken: 'at');

    expect(credential.providerId, 'google.com');
    expect(
      credential.nativeCredential,
      isA<GoogleAuthCredential>()
          .having((it) => it.idToken, 'idToken', 'id')
          .having((it) => it.accessToken, 'accessToken', 'at'),
    );
  });

  test('apple uses the type that every platform knows', () {
    final credential = FireCredential.apple(idToken: 'id', rawNonce: 'nonce');

    expect(credential.providerId, 'apple.com');
    expect(
      credential.nativeCredential,
      isA<OAuthCredential>()
          .having((it) => it.signInMethod, 'signInMethod', 'oauth')
          .having((it) => it.idToken, 'idToken', 'id')
          .having((it) => it.rawNonce, 'rawNonce', 'nonce'),
    );
  });

  test('email holds the address and the password', () {
    final credential = FireCredential.email(
      email: 'a@example.com',
      password: 'secret1',
    );

    expect(credential.providerId, 'password');
    expect(
      credential.nativeCredential,
      isA<EmailAuthCredential>()
          .having((it) => it.email, 'email', 'a@example.com')
          .having((it) => it.password, 'password', 'secret1'),
    );
  });

  test('native keeps the credential of the SDK', () {
    final native = GithubAuthProvider.credential('token');

    expect(FireCredential.native(native).nativeCredential, same(native));
  });

  test('toString does not leak the token', () {
    expect(
      '${FireCredential.google(idToken: 'secret')}',
      'FireCredential(google.com)',
    );
  });

  test('a code that is empty is a problem', () {
    FireCredential phone(String code) => FireCredential.native(
      PhoneAuthProvider.credential(verificationId: 'v', smsCode: code),
    );

    expect(problemOf(phone(''))?.code, AuthErrorCode.invalidVerificationCode);
    expect(problemOf(phone('123456')), isNull);
    expect(problemOf(FireCredential.google(idToken: 'id')), isNull);
  });

  test('an empty email or password is a problem', () {
    AuthErrorCode? problem(String email, String password) =>
        problemOf(FireCredential.email(email: email, password: password))?.code;

    expect(problem('', 'secret1'), AuthErrorCode.invalidEmail);
    expect(problem('a@example.com', ''), AuthErrorCode.invalidCredentials);
    expect(problem('a@example.com', 'secret1'), isNull);
  });
}
