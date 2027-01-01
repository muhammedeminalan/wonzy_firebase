// What was written shows in the next read.
// ignore_for_file: unused_result

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';

import '../support/auth_stubs.dart';

const _email = 'a@example.com';

void main() {
  final start = DateTime.utc(2027, 1, 1, 9);
  const lockout = Duration(seconds: 30);

  late DateTime now;
  late StubAuth sdk;
  late WonzyAuth auth;

  setUp(() {
    now = start;
    sdk = StubAuth();
    auth = WonzyAuth(
      sdk,
      config: const AuthConfig(throttle: SignInThrottle()),
      clock: () => now,
    );
  });

  void answer(String? code) => sdk.script.error = code == null
      ? null
      : FirebaseAuthException(code: code, message: 'raw $code');

  Future<AuthError?> signIn([String email = _email]) async =>
      (await auth.signInWithEmail(email: email, password: 'x')).errorOrNull;

  Future<void> fail(int times, {String email = _email}) async {
    answer('wrong-password');
    for (var i = 0; i < times; i++) {
      expect((await signIn(email))?.code, AuthErrorCode.invalidCredentials);
    }
  }

  Future<bool> isLocked([String email = _email]) async =>
      (await signIn(email))?.code == AuthErrorCode.lockedOut;

  test('is off by default', () async {
    auth = WonzyAuth(sdk);

    await fail(20);
  });

  test('locks the address after the fifth wrong password', () async {
    await fail(5);
    sdk.script.calls.clear();

    final error = await signIn();

    expect(error?.code, AuthErrorCode.lockedOut);
    expect(error?.retryAfter, lockout);
    expect(sdk.script.calls, isEmpty, reason: 'the SDK is not asked');
  });

  test('says how much time is left, and opens after it', () async {
    await fail(5);

    now = start.add(const Duration(seconds: 29));
    expect((await signIn())?.retryAfter, const Duration(seconds: 1));

    now = start.add(lockout);
    await fail(5);
    expect(await isLocked(), isTrue, reason: 'the count starts again');
  });

  test('forgets wrong passwords when nobody tries for a while', () async {
    await fail(4);
    now = now.add(lockout);

    await fail(4);
    expect(await isLocked(), isFalse);
  });

  test('a wrong password in time keeps the earlier ones', () async {
    for (var i = 0; i < 5; i++) {
      now = now.add(const Duration(seconds: 29));
      await fail(1);
    }

    final error = await signIn();

    expect(error?.code, AuthErrorCode.lockedOut);
    expect(error?.retryAfter, lockout, reason: 'since the last one');
  });

  test('opens when somebody sets the clock back', () async {
    await fail(5);
    now = start.subtract(const Duration(days: 365));

    expect(await isLocked(), isFalse);
  });

  test('a success starts the count again', () async {
    await fail(4);
    answer(null);
    expect(await signIn(), isNull);

    await fail(4);
    answer(null);
    expect(await signIn(), isNull);
  });

  test('so does a right password that needs a second factor', () async {
    await fail(4);
    sdk.script.error = StubMultiFactorException(StubResolver());
    expect((await signIn())?.code, AuthErrorCode.secondFactorRequired);

    await fail(4);
    expect(await isLocked(), isFalse);
  });

  test('other failures neither count nor start the count again', () async {
    await fail(4);
    for (final code in ['network-request-failed', 'too-many-requests']) {
      answer(code);
      for (var i = 0; i < 5; i++) {
        expect((await signIn())?.code, isNot(AuthErrorCode.lockedOut));
      }
    }

    await fail(1);
    expect(await isLocked(), isTrue);
  });

  test('an unknown address is locked like any other', () async {
    answer('user-not-found');
    for (var i = 0; i < 5; i++) {
      await signIn();
    }

    expect(await isLocked(), isTrue);
  });

  test('counts each address alone, whatever its case', () async {
    await fail(3);
    await fail(2, email: ' A@Example.com ');

    expect(await isLocked('A@EXAMPLE.COM'), isTrue);
    expect(await isLocked('b@example.com'), isFalse);
  });

  test('a failure that comes in while locked makes it no longer', () async {
    auth = WonzyAuth(
      sdk,
      config: const AuthConfig(throttle: SignInThrottle()),
      // A second goes by whenever the lock looks at the clock.
      clock: () => now = now.add(const Duration(seconds: 1)),
    );
    answer('wrong-password');
    await Future.wait([for (var i = 0; i < 9; i++) signIn()]);

    final left = (await signIn())!.retryAfter!;

    // The lock looked at the clock for each of the five that counted.
    final lockedAt = start.add(const Duration(seconds: 5));
    expect(now.add(left), lockedAt.add(lockout));
  });

  test('a credential with a password counts too', () async {
    sdk.currentUser = StubUser(script: sdk.script);
    final wrong = FireCredential.email(email: _email, password: 'x');

    await fail(3);
    await auth.signInWithCredential(wrong);
    await auth.reauthenticateWithCredential(wrong);

    for (final result in [
      await auth.signInWithCredential(wrong),
      await auth.reauthenticateWithCredential(wrong),
    ]) {
      expect(result.errorOrNull?.code, AuthErrorCode.lockedOut);
    }
  });

  test('proving who is there with another address counts too', () async {
    sdk.currentUser = StubUser(script: sdk.script);
    final other = FireCredential.email(email: _email, password: 'x');

    for (final code in [
      'user-not-found',
      'user-mismatch',
      'wrong-password',
      'user-not-found',
      'user-mismatch',
    ]) {
      answer(code);
      final result = await auth.reauthenticateWithCredential(other);
      expect(result.errorOrNull?.code, AuthErrorCode.invalidCredentials);
    }

    final locked = await auth.reauthenticateWithCredential(other);
    expect(locked.errorOrNull?.code, AuthErrorCode.lockedOut);
  });

  test('a link from an email has nothing to do with the lock', () async {
    sdk.currentUser = StubUser(script: sdk.script);
    final link = FireCredential.native(
      EmailAuthProvider.credentialWithLink(email: _email, emailLink: 'link'),
    );

    answer('invalid-credential');
    for (var i = 0; i < 5; i++) {
      await auth.signInWithCredential(link);
      await auth.reauthenticateWithCredential(link);
    }
    expect(await isLocked(), isFalse, reason: 'a bad link does not count');

    await fail(4);
    expect(await isLocked(), isTrue);
    answer(null);
    expect((await auth.signInWithCredential(link)).isSuccess, isTrue);
    expect((await auth.reauthenticateWithCredential(link)).isSuccess, isTrue);
    expect(await isLocked(), isTrue, reason: 'a good link does not open it');
  });

  test('a lock does not stop other ways to sign in', () async {
    await fail(5);
    answer(null);

    final google = await auth.signInWithCredential(
      FireCredential.google(idToken: 'id'),
    );
    final registered = await auth.registerWithEmail(
      email: _email,
      password: 'secret1',
    );

    expect(google.isSuccess, isTrue);
    expect(registered.isSuccess, isTrue);
  });

  test('takes other limits', () async {
    auth = WonzyAuth(
      sdk,
      config: const AuthConfig(
        throttle: SignInThrottle(maxFailures: 2, lockout: Duration(minutes: 1)),
      ),
      clock: () => now,
    );
    await fail(2);

    expect((await signIn())?.retryAfter, const Duration(minutes: 1));
  });
}
