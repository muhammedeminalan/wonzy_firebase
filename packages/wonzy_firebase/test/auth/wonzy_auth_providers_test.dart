import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';
import 'package:wonzy_firebase/src/auth/auth_platform.dart';

import '../support/auth_stubs.dart';

void main() {
  late StubAuth sdk;
  late WonzyAuth auth;

  setUp(() {
    sdk = StubAuth();
    auth = WonzyAuth(sdk);
  });

  void failWith(String code) =>
      sdk.script.error = FirebaseAuthException(code: code);

  final signIns = <String, Future<AuthResult<FireUser>> Function()>{
    'signInAnonymously': () => auth.signInAnonymously(),
    'signInWithProvider google.com': () =>
        auth.signInWithProvider(FireProvider.google()),
    'signInWithProvider apple.com': () =>
        auth.signInWithProvider(FireProvider.apple()),
    'signInWithCredential google.com': () =>
        auth.signInWithCredential(FireCredential.google(idToken: 'id')),
  };

  for (final MapEntry(key: sdkCall, value: signIn) in signIns.entries) {
    group(sdkCall, () {
      test('returns who is signed in', () async {
        sdk.nextUser = StubUser(uid: 'u7');

        final result = await signIn();

        expect(result.dataOrNull, const FireUser(uid: 'u7'));
        expect(sdk.script.calls, [sdkCall]);
      });

      test('returns what goes wrong', () async {
        for (final (sdkCode, code) in const [
          ('canceled', AuthErrorCode.cancelled),
          ('invalid-credential', AuthErrorCode.invalidCredentials),
          ('operation-not-allowed', AuthErrorCode.misconfigured),
          ('unsupported-platform', AuthErrorCode.unsupportedPlatform),
          (
            'account-exists-with-different-credential',
            AuthErrorCode.accountExistsWithDifferentCredential,
          ),
        ]) {
          failWith(sdkCode);
          expect((await signIn()).errorOrNull?.code, code, reason: sdkCode);
        }
      });
    });
  }

  test('the window of a provider may stay open', () {
    fakeAsync((async) {
      sdk.script.hangs = true;
      AuthResult<FireUser>? provider;
      AuthResult<FireUser>? credential;
      unawaited(
        auth
            .signInWithProvider(FireProvider.google())
            .then((result) => provider = result),
      );
      unawaited(
        auth
            .signInWithCredential(FireCredential.google(idToken: 'id'))
            .then((result) => credential = result),
      );

      async.elapse(const Duration(hours: 1));

      expect(provider, isNull);
      expect(credential?.errorOrNull?.code, AuthErrorCode.timeout);
    });
  });

  test('a provider opens a pop-up in a browser', () async {
    debugIsWebOverride = true;
    addTearDown(() => debugIsWebOverride = null);

    final result = await auth.signInWithProvider(FireProvider.google());

    expect(result.dataOrNull, const FireUser(uid: 'u1'));
    expect(sdk.script.calls, ['signInWithPopup google.com']);
  });

  test('a provider fails on Windows without asking the SDK', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final result = await auth.signInWithProvider(FireProvider.google());

    expect(result.errorOrNull?.code, AuthErrorCode.unsupportedPlatform);
    expect(sdk.script.calls, isEmpty);
  });

  test('an empty code does not reach the SDK', () async {
    final result = await auth.signInWithCredential(
      FireCredential.native(
        PhoneAuthProvider.credential(verificationId: 'v', smsCode: ''),
      ),
    );

    expect(result.errorOrNull?.code, AuthErrorCode.invalidVerificationCode);
    expect(sdk.script.calls, isEmpty);
  });
}
