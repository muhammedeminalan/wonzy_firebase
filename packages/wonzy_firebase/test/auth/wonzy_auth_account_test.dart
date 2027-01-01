import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';
import 'package:wonzy_firebase/src/auth/auth_platform.dart';

import '../support/auth_stubs.dart';

void main() {
  late SdkScript script;
  late StubUser user;
  late StubAuth sdk;
  late WonzyAuth auth;

  setUp(() {
    script = SdkScript();
    user = StubUser(script: script, isAnonymous: true);
    sdk = StubAuth(currentUser: user, script: script);
    auth = WonzyAuth(sdk);
  });

  void failWith(String code) =>
      script.error = FirebaseAuthException(code: code, message: 'raw $code');

  final google = FireCredential.google(idToken: 'id');
  final email = FireCredential.email(
    email: 'a@example.com',
    password: 'secret1',
  );

  final calls = <String, Future<AuthResult<Object?>> Function()>{
    'linkWithProvider google.com': () =>
        auth.linkWithProvider(FireProvider.google()),
    'linkWithCredential google.com': () => auth.linkWithCredential(google),
    'linkWithCredential password': () => auth.linkWithCredential(email),
    'unlink google.com': () => auth.unlink('google.com'),
    'reauthenticateWithProvider apple.com': () =>
        auth.reauthenticateWithProvider(FireProvider.apple()),
    'reauthenticateWithCredential password': () =>
        auth.reauthenticateWithCredential(email),
    'delete': () => auth.deleteAccount(),
  };

  for (final MapEntry(key: sdkCall, value: call) in calls.entries) {
    group(sdkCall, () {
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
          ('wrong-password', AuthErrorCode.invalidCredentials),
          ('no-such-provider', AuthErrorCode.providerNotLinked),
          ('provider-already-linked', AuthErrorCode.providerAlreadyLinked),
          ('network-request-failed', AuthErrorCode.unavailable),
        ]) {
          failWith(sdkCode);
          final result = await call();
          expect(result.errorOrNull?.code, code, reason: sdkCode);
          expect(result.errorOrNull?.message, 'raw $sdkCode');
        }
      });
    });
  }

  test('a missing user is the one of the session', () async {
    for (final MapEntry(key: name, value: call) in calls.entries) {
      if (name.startsWith('reauthenticate')) continue;
      failWith('user-not-found');

      final result = await call();

      expect(
        result.errorOrNull?.code,
        AuthErrorCode.unauthenticated,
        reason: name,
      );
    }
  });

  test('in a browser, each call opens its own pop-up', () async {
    debugIsWebOverride = true;
    addTearDown(() => debugIsWebOverride = null);

    final linked = await auth.linkWithProvider(FireProvider.google());
    final proven = await auth.reauthenticateWithProvider(FireProvider.apple());

    expect(linked.isSuccess, isTrue);
    expect(proven.isSuccess, isTrue);
    expect(script.calls, [
      'linkWithPopup google.com',
      'reauthenticateWithPopup apple.com',
    ]);
  });

  group('reauthenticating', () {
    // The SDK documents both. The web has only the second one, for an address
    // that nobody has as well.
    const otherAccount = ['user-not-found', 'user-mismatch'];

    test('tells nobody whether an address has an account', () async {
      for (final sdkCode in [...otherAccount, 'wrong-password']) {
        failWith(sdkCode);

        final error = (await auth.reauthenticateWithCredential(
          email,
        )).errorOrNull;

        expect(error?.code, AuthErrorCode.invalidCredentials, reason: sdkCode);
        expect(error?.message, 'raw $sdkCode', reason: 'logs still know');
        expect(error?.cause, same(script.error));
      }
    });

    test('tells the owner of an account that it is the wrong one', () async {
      for (final prove in [
        () => auth.reauthenticateWithProvider(FireProvider.google()),
        () => auth.reauthenticateWithCredential(google),
      ]) {
        for (final sdkCode in otherAccount) {
          failWith(sdkCode);

          final result = await prove();

          expect(
            result.errorOrNull?.code,
            AuthErrorCode.userMismatch,
            reason: sdkCode,
          );
        }
      }
    });
  });

  group('linking', () {
    test('returns the user with the new account', () async {
      user.nextUser = StubUser(providers: ['google.com']);
      const linked = FireUser(uid: 'u1', providerIds: {'google.com'});

      final byProvider = await auth.linkWithProvider(FireProvider.google());
      final byCredential = await auth.linkWithCredential(google);

      expect(byProvider.dataOrNull, linked);
      expect(byCredential.dataOrNull, linked);
    });

    test('tells the owner of an account that it is in use', () async {
      for (final link in [
        () => auth.linkWithProvider(FireProvider.google()),
        () => auth.linkWithCredential(google),
      ]) {
        failWith('credential-already-in-use');
        final sameAccount = (await link()).errorOrNull;
        failWith('email-already-in-use');
        final sameAddress = (await link()).errorOrNull;

        expect(sameAccount?.code, AuthErrorCode.credentialAlreadyInUse);
        expect(
          sameAddress?.code,
          AuthErrorCode.accountExistsWithDifferentCredential,
        );
        expect(sameAddress?.message, 'raw email-already-in-use');
        expect(sameAddress?.cause, same(script.error));
        expect(sameAddress?.stackTrace, isNotNull);
      }
    });

    test('tells nobody that an address that was typed is in use', () async {
      for (final sdkCode in [
        'credential-already-in-use',
        'email-already-in-use',
      ]) {
        failWith(sdkCode);

        final result = await auth.linkWithCredential(email);

        expect(
          result.errorOrNull?.code,
          AuthErrorCode.invalidCredentials,
          reason: sdkCode,
        );
      }
    });
  });

  test('unlink returns the user without the account', () async {
    user.nextUser = StubUser(providers: ['password']);

    final result = await auth.unlink('google.com');

    expect(
      result.dataOrNull,
      const FireUser(uid: 'u1', providerIds: {'password'}),
    );
  });

  test('reauthentication does not hand out the answer of the SDK', () async {
    const nothing = FireSuccess<void, AuthError>(null);

    expect(await auth.reauthenticateWithCredential(email), nothing);
    expect(
      await auth.reauthenticateWithProvider(FireProvider.google()),
      nothing,
    );
  });

  test('a credential without a secret does not reach the SDK', () async {
    final empty = FireCredential.email(email: 'a@example.com', password: '');

    final linked = await auth.linkWithCredential(empty);
    final proven = await auth.reauthenticateWithCredential(empty);

    expect(linked.errorOrNull?.code, AuthErrorCode.invalidCredentials);
    expect(proven.errorOrNull?.code, AuthErrorCode.invalidCredentials);
    expect(script.calls, isEmpty);
  });

  test('only the calls that open a window wait for ever', () {
    fakeAsync((async) {
      script.hangs = true;
      final done = <String>{};
      for (final MapEntry(key: name, value: call) in calls.entries) {
        unawaited(call().then((_) => done.add(name)));
      }

      async.elapse(const Duration(hours: 1));

      expect(calls.keys.toSet().difference(done), {
        'linkWithProvider google.com',
        'reauthenticateWithProvider apple.com',
      });
    });
  });

  test('a provider fails on Windows without asking the SDK', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final linked = await auth.linkWithProvider(FireProvider.google());
    final proven = await auth.reauthenticateWithProvider(FireProvider.google());

    expect(linked.errorOrNull?.code, AuthErrorCode.unsupportedPlatform);
    expect(proven.errorOrNull?.code, AuthErrorCode.unsupportedPlatform);
    expect(script.calls, isEmpty);
  });

  test('the documented flow for a recent login works', () async {
    failWith('requires-recent-login');
    final first = await auth.deleteAccount();
    expect(first.errorOrNull?.code, AuthErrorCode.requiresRecentLogin);

    script.error = null;
    final proof = await auth.reauthenticateWithCredential(email);
    expect(proof.isSuccess, isTrue);
    final second = await auth.deleteAccount();

    expect(second.isSuccess, isTrue);
    expect(script.calls, [
      'delete',
      'reauthenticateWithCredential password',
      'delete',
    ]);
  });
}
