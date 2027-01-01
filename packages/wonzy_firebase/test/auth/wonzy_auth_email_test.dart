import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';

import '../support/auth_stubs.dart';

const _email = 'a@example.com';
const _password = 'secret1';

void main() {
  late StubAuth sdk;
  late WonzyAuth auth;

  setUp(() {
    sdk = StubAuth();
    auth = WonzyAuth(sdk);
  });

  void failWith(String code) => sdk.script.error = FirebaseAuthException(
    code: code,
    message: 'raw $code',
  );

  final signIns = {
    'registerWithEmail': (String email, String password) =>
        auth.registerWithEmail(email: email, password: password),
    'signInWithEmail': (String email, String password) =>
        auth.signInWithEmail(email: email, password: password),
  };

  for (final MapEntry(key: name, value: signIn) in signIns.entries) {
    group(name, () {
      test('returns who is signed in', () async {
        sdk.nextUser = StubUser(uid: 'u7', email: _email);

        final result = await signIn(_email, _password);

        expect(result.dataOrNull, const FireUser(uid: 'u7', email: _email));
        expect(auth.currentUser?.uid, 'u7');
        expect(sdk.script.calls.single, endsWith('$_email $_password'));
      });

      test('no failure says whether the account exists', () async {
        // With and without email enumeration protection.
        const codes = [
          'email-already-in-use',
          'user-not-found',
          'wrong-password',
          'invalid-credential',
          'invalid-login-credentials',
        ];
        final errors = <AuthError?>[];
        for (final code in codes) {
          failWith(code);
          errors.add((await signIn(_email, _password)).errorOrNull);
        }

        expect(errors.map((error) => error?.code).toSet(), {
          AuthErrorCode.invalidCredentials,
        });
        expect(
          errors.map((error) => error?.message),
          codes.map((code) => 'raw $code'),
          reason: 'logs still know',
        );
      });

      test('returns the other failures', () async {
        for (final (sdkCode, code) in const [
          ('invalid-email', AuthErrorCode.invalidEmail),
          ('weak-password', AuthErrorCode.weakPassword),
          ('user-disabled', AuthErrorCode.userDisabled),
          ('too-many-requests', AuthErrorCode.tooManyRequests),
          ('network-request-failed', AuthErrorCode.unavailable),
          ('operation-not-allowed', AuthErrorCode.misconfigured),
        ]) {
          failWith(sdkCode);
          final result = await signIn(_email, _password);
          expect(result.errorOrNull?.code, code, reason: sdkCode);
        }
      });

      test('an empty email does not reach the SDK', () async {
        final result = await signIn('', _password);

        expect(result.errorOrNull?.code, AuthErrorCode.invalidEmail);
        expect(sdk.script.calls, isEmpty);
      });

      test('gives up when the server does not answer', () {
        fakeAsync((async) {
          sdk.script.hangs = true;
          AuthResult<FireUser>? result;
          unawaited(signIn(_email, _password).then((value) => result = value));

          async.elapse(const Duration(seconds: 15));

          expect(result?.errorOrNull?.code, AuthErrorCode.timeout);
        });
      });

      test('still signs in when the answer comes too late', () {
        fakeAsync((async) {
          final server = Completer<void>();
          sdk.script.delay = server.future;
          AuthResult<FireUser>? result;
          unawaited(signIn(_email, _password).then((value) => result = value));
          async.elapse(const Duration(seconds: 15));
          expect(result?.errorOrNull?.code, AuthErrorCode.timeout);

          sdk.script.delay = null;
          AuthResult<void>? signedOut;
          unawaited(auth.signOut().then((value) => signedOut = value));
          async.flushMicrotasks();
          expect(signedOut?.isSuccess, isTrue);
          expect(auth.currentUser, isNull);

          server.complete();
          async.flushMicrotasks();
          expect(auth.currentUser?.uid, 'u1', reason: 'signOut stops nothing');
          expect(result?.errorOrNull?.code, AuthErrorCode.timeout);
        });
      });

      test('a success without a user is unexpected', () async {
        sdk.nextUser = null;

        final result = await signIn(_email, _password);

        expect(result.errorOrNull?.code, AuthErrorCode.unknown);
      });
    });
  }

  test('an empty password does not reach the SDK', () async {
    final registered = await auth.registerWithEmail(
      email: _email,
      password: '',
    );
    final signedIn = await auth.signInWithEmail(email: _email, password: '');

    expect(registered.errorOrNull?.code, AuthErrorCode.weakPassword);
    expect(signedIn.errorOrNull?.code, AuthErrorCode.invalidCredentials);
    expect(sdk.script.calls, isEmpty);
  });
}
