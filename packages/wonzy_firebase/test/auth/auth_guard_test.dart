import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';
import 'package:wonzy_firebase/src/auth/auth_config.dart' show checkAuthConfig;
import 'package:wonzy_firebase/src/auth/auth_guard.dart';

FirebaseAuthException _sdk(String code) => FirebaseAuthException(code: code);

/// A call that nobody ever answers.
Future<int> _never() => Completer<int>().future;

void main() {
  const timeout = Duration(seconds: 15);
  const justBefore = Duration(milliseconds: 1);
  const guard = AuthGuard(AuthConfig());

  test('returns what the SDK answers', () async {
    expect(
      await guard.run(() async => 1),
      const FireSuccess<int, AuthError>(1),
    );
    expect(
      await guard.runWithUser(() async => 1),
      const FireSuccess<int, AuthError>(1),
    );
  });

  test('turns an error into a failure, also one without a future', () async {
    final late = await guard.run<int>(() async => throw _sdk('user-disabled'));
    final early = await guard.run<int>(() => throw _sdk('user-disabled'));

    expect(late.errorOrNull?.code, AuthErrorCode.userDisabled);
    expect(early.errorOrNull?.code, AuthErrorCode.userDisabled);
  });

  test('passes on that the call is about the session', () async {
    Future<int> action() async => throw _sdk('user-not-found');

    final inSession = await guard.run(action, isSignedIn: true);
    final outside = await guard.run(action);

    expect(inSession.errorOrNull?.code, AuthErrorCode.unauthenticated);
    expect(outside.errorOrNull?.code, AuthErrorCode.invalidCredentials);
  });

  test('fails with timeout when the server does not answer in time', () {
    fakeAsync((async) {
      AuthResult<int>? result;
      unawaited(guard.run(_never).then((value) => result = value));

      async.elapse(timeout - justBefore);
      expect(result, isNull);

      async.elapse(justBefore);
      expect(result?.errorOrNull?.code, AuthErrorCode.timeout);
    });
  });

  test('waits for the user without a limit', () {
    fakeAsync((async) {
      AuthResult<int>? result;
      unawaited(guard.runWithUser(_never).then((value) => result = value));

      async.elapse(const Duration(hours: 1));

      expect(result, isNull);
    });
  });

  group('onUnexpectedError', () {
    test('gets unexpected errors only, with the original stack', () async {
      final reported = <AuthError>[];
      final guard = AuthGuard(AuthConfig(onUnexpectedError: reported.add));
      final stack = StackTrace.fromString('the original stack');

      await guard.run<int>(() async => throw _sdk('wrong-password'));
      expect(reported, isEmpty);

      final result = await guard.run<int>(
        () => Error.throwWithStackTrace(_sdk('internal-error'), stack),
      );
      expect(reported.single, same(result.errorOrNull));
      expect('${reported.single.stackTrace}', contains('the original stack'));
    });

    test('may throw, now or later', () async {
      for (final listener in <void Function(AuthError)>[
        (_) => throw StateError('now'),
        (_) async => throw StateError('later'),
      ]) {
        final guard = AuthGuard(AuthConfig(onUnexpectedError: listener));

        final result = await guard.run<int>(() async => throw _sdk('odd'));
        await pumpEventQueue();

        expect(result.errorOrNull?.code, AuthErrorCode.unknown);
      }
    });
  });

  test('a config that cannot work is rejected', () {
    DateTime now() => DateTime.utc(2027);
    AuthConfig throttled({int maxFailures = 1, int seconds = 1}) => AuthConfig(
      throttle: SignInThrottle(
        clock: now,
        maxFailures: maxFailures,
        lockout: Duration(seconds: seconds),
      ),
    );

    for (final config in [
      const AuthConfig(timeout: Duration.zero),
      throttled(maxFailures: 0),
      throttled(seconds: 0),
    ]) {
      expect(() => checkAuthConfig(config), throwsArgumentError);
    }
    for (final config in [const AuthConfig(), throttled()]) {
      expect(() => checkAuthConfig(config), returnsNormally);
    }
  });
}
