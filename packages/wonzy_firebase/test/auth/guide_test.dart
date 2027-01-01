// The code of doc/auth.md, compiled and run.
//
// The code prints, as examples do.
// ignore_for_file: avoid_print

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';

import '../support/auth_stubs.dart';
import '../support/snippets.dart';

/// Somebody who has signed in long ago.
class _StaleUser extends StubUser {
  _StaleUser({super.email}) {
    script.error = FirebaseAuthException(code: 'requires-recent-login');
  }

  @override
  Future<UserCredential> reauthenticateWithCredential(
    AuthCredential credential,
  ) {
    script.error = null;
    return super.reauthenticateWithCredential(credential);
  }
}

void main() {
  const email = 'a@example.com';
  const password = 'secret1';
  late StubAuth sdk;
  late WonzyAuth auth;

  setUp(() {
    sdk = StubAuth();
    auth = WonzyAuth(sdk);
  });

  test('every block is in this file', () {
    expectSnippets('doc/auth.md', sources: ['test/auth/guide_test.dart']);
  });

  test('the code that needs an app gets as far as asking for it', () {
    final asksForAnApp = throwsA(isA<FirebaseException>());
    expect(() async {
      final auth = WonzyAuth(FirebaseAuth.instance);
      final result = await auth.signInWithEmail(
        email: email,
        password: password,
      );
      return result;
    }, asksForAnApp);
    expect(() {
      final patient = WonzyAuth(
        FirebaseAuth.instance,
        config: const AuthConfig(throttle: SignInThrottle()),
      );
      return patient;
    }, asksForAnApp);
  });

  test('tells who is there', () async {
    sdk.currentUser = StubUser(displayName: 'Ada');
    await expectLater(() async {
      auth.watchUser().listen((result) {
        final user = result.dataOrNull;
        print(
          user == null ? 'Nobody is signed in.' : 'Hello ${user.displayName}',
        );
      });
      await pumpEventQueue();
    }, prints('Hello Ada\n'));
  });

  test('has a text for every failure', () async {
    Future<String> signIn() async {
      final result = await auth.signInWithEmail(
        email: email,
        password: password,
      );
      final text = switch (result) {
        FireSuccess(:final data) => 'Hello ${data.email}',
        FireFailure(:final error) => switch (error.code) {
          AuthErrorCode.invalidCredentials =>
            'The address or the password is wrong.',
          AuthErrorCode.tooManyRequests => 'Too many attempts. Please wait.',
          AuthErrorCode.unavailable ||
          AuthErrorCode.timeout => 'You seem to be offline.',
          _ => 'Something went wrong. Please try again.',
        },
      };
      return text;
    }

    sdk.nextUser = StubUser(email: email);
    expect(await signIn(), 'Hello a@example.com');
    for (final code in ['user-not-found', 'wrong-password']) {
      sdk.script.error = FirebaseAuthException(code: code);
      expect(await signIn(), 'The address or the password is wrong.');
    }
  });

  test('signs in with a provider', () async {
    const idToken = 'token';
    final google = await auth.signInWithProvider(FireProvider.google());
    expect(google.isSuccess, isTrue);
    final credential = FireCredential.google(idToken: idToken);
    final withPlugin = await auth.signInWithCredential(credential);
    expect(withPlugin.isSuccess, isTrue);
  });

  test('deletes an account after asking again', () async {
    final user = _StaleUser(email: email);
    sdk.currentUser = user;
    final calls = user.script.calls;

    var deleted = await auth.deleteAccount();
    if (deleted.errorOrNull?.code == AuthErrorCode.requiresRecentLogin) {
      final proof = FireCredential.email(email: email, password: password);
      final proved = await auth.reauthenticateWithCredential(proof);
      if (proved.isSuccess) deleted = await auth.deleteAccount();
    }

    expect(deleted.isSuccess, isTrue);
    expect(calls, hasLength(3));
  });
}
