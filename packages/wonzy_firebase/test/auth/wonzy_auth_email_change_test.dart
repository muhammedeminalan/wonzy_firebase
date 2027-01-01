import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';

import '../support/auth_stubs.dart';

const _email = 'new@example.com';

void main() {
  late SdkScript script;
  late StubUser user;
  late StubAuth sdk;
  late WonzyAuth auth;

  setUp(() {
    script = SdkScript();
    user = StubUser(script: script);
    sdk = StubAuth(currentUser: user, script: script);
    auth = WonzyAuth(sdk);
  });

  void failWith(String code) =>
      script.error = FirebaseAuthException(code: code);

  void expectTimeout(Future<AuthResult<Object?>> Function() call) {
    fakeAsync((async) {
      script.hangs = true;
      AuthResult<Object?>? result;
      unawaited(call().then((value) => result = value));

      async.elapse(const Duration(seconds: 15));

      expect(result?.errorOrNull?.code, AuthErrorCode.timeout);
    });
  }

  final sessionCalls =
      <String, (String, Future<AuthResult<Object?>> Function())>{
        'sendEmailVerification': (
          'sendEmailVerification',
          () => auth.sendEmailVerification(),
        ),
        'reload': ('reload', () => auth.reload()),
        'changePassword': (
          'updatePassword secret2',
          () => auth.changePassword('secret2'),
        ),
        'requestEmailChange': (
          'verifyBeforeUpdateEmail $_email',
          () => auth.requestEmailChange(_email),
        ),
      };

  for (final MapEntry(key: name, value: (sdkCall, call))
      in sessionCalls.entries) {
    group(name, () {
      test('asks the SDK once', () async {
        final result = await call();

        expect(result.isSuccess, isTrue);
        expect(script.calls, [sdkCall]);
      });

      test('fails when nobody is signed in', () async {
        sdk.currentUser = null;

        final result = await call();

        expect(result.errorOrNull?.code, AuthErrorCode.unauthenticated);
        expect(script.calls, isEmpty);
      });

      test('returns what goes wrong', () async {
        for (final (sdkCode, code) in const [
          ('requires-recent-login', AuthErrorCode.requiresRecentLogin),
          ('user-not-found', AuthErrorCode.unauthenticated),
          ('network-request-failed', AuthErrorCode.unavailable),
          ('weak-password', AuthErrorCode.weakPassword),
        ]) {
          failWith(sdkCode);
          final result = await call();
          expect(result.errorOrNull?.code, code, reason: sdkCode);
        }
      });

      test('gives up when the server does not answer', () {
        expectTimeout(call);
      });
    });
  }

  group('reload', () {
    test('returns the new state', () async {
      user.onReload = () => sdk.currentUser = StubUser(emailVerified: true);

      final result = await auth.reload();

      expect(result.dataOrNull?.isEmailVerified, isTrue);
    });

    test('fails when the session ends in the meantime', () async {
      user.onReload = () => sdk.currentUser = null;

      final result = await auth.reload();

      expect(result.errorOrNull?.code, AuthErrorCode.unauthenticated);
    });
  });

  group('sendPasswordReset', () {
    test('asks the SDK, also when nobody is signed in', () async {
      sdk.currentUser = null;

      final result = await auth.sendPasswordReset(_email);

      expect(result.isSuccess, isTrue);
      expect(script.calls, ['sendPasswordResetEmail $_email']);
    });

    test('gives up when the server does not answer', () {
      expectTimeout(() => auth.sendPasswordReset(_email));
    });

    test('does not say that there is no account', () async {
      failWith('user-not-found');

      expect((await auth.sendPasswordReset(_email)).isSuccess, isTrue);
    });

    test('returns the other failures', () async {
      for (final (sdkCode, code) in const [
        ('invalid-email', AuthErrorCode.invalidEmail),
        ('too-many-requests', AuthErrorCode.tooManyRequests),
        ('network-request-failed', AuthErrorCode.unavailable),
      ]) {
        failWith(sdkCode);
        final result = await auth.sendPasswordReset(_email);
        expect(result.errorOrNull?.code, code, reason: sdkCode);
      }
    });
  });

  test('requestEmailChange does not say that the address is taken', () async {
    failWith('email-already-in-use');

    expect((await auth.requestEmailChange(_email)).isSuccess, isTrue);
  });

  test('an empty text does not reach the SDK', () async {
    final reset = await auth.sendPasswordReset('');
    final change = await auth.requestEmailChange('');
    final password = await auth.changePassword('');

    expect(reset.errorOrNull?.code, AuthErrorCode.invalidEmail);
    expect(change.errorOrNull?.code, AuthErrorCode.invalidEmail);
    expect(password.errorOrNull?.code, AuthErrorCode.weakPassword);
    expect(script.calls, isEmpty);
  });
}
