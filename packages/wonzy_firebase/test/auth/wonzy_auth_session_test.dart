import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';

import '../support/auth_stubs.dart';

void main() {
  late StubAuth sdk;
  late WonzyAuth auth;

  setUp(() {
    sdk = StubAuth();
    auth = WonzyAuth(sdk);
  });

  test('a config that cannot work is rejected', () {
    expect(
      () => WonzyAuth(sdk, config: const AuthConfig(timeout: Duration.zero)),
      throwsArgumentError,
    );
  });

  test('currentUser follows the SDK', () {
    expect(auth.currentUser, isNull);

    sdk.currentUser = StubUser();

    expect(auth.currentUser, const FireUser(uid: 'u1'));
  });

  group('watchUser', () {
    late List<AuthResult<FireUser?>> events;

    setUp(() => events = []);

    test('starts with the current user and follows changes', () async {
      final subscription = auth.watchUser().listen(events.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      sdk.changes
        ..add(StubUser())
        ..add(StubUser(emailVerified: true))
        ..add(null);
      await pumpEventQueue();

      expect(events.map((event) => event.dataOrNull), const [
        null,
        FireUser(uid: 'u1'),
        FireUser(uid: 'u1', isEmailVerified: true),
        null,
      ]);
      expect(events.every((event) => event.isSuccess), isTrue);
    });

    test('stays silent when only the token is new', () async {
      sdk.currentUser = StubUser();
      final subscription = auth.watchUser().listen(events.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      sdk.changes.add(StubUser());
      await pumpEventQueue();

      expect(events, hasLength(1));
    });

    test('an error is an event, and the stream goes on', () async {
      final exception = FirebaseAuthException(code: 'user-token-expired');
      final subscription = auth.watchUser().listen(events.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      sdk.changes
        ..addError(exception)
        ..add(StubUser());
      await pumpEventQueue();

      expect(events, hasLength(3));
      expect(events[1].errorOrNull?.code, AuthErrorCode.unauthenticated);
      expect(events[1].errorOrNull?.cause, same(exception));
      expect(events[2].dataOrNull, const FireUser(uid: 'u1'));
    });

    test('reports an unexpected error', () async {
      final reported = <AuthError>[];
      auth = WonzyAuth(
        sdk,
        config: AuthConfig(onUnexpectedError: reported.add),
      );
      final subscription = auth.watchUser().listen(events.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      sdk.changes.addError(FirebaseAuthException(code: 'internal-error'));
      await pumpEventQueue();

      expect(reported.single.code, AuthErrorCode.unknown);
    });

    test('reports an unexpected error once for each listener', () async {
      final reported = <AuthError>[];
      auth = WonzyAuth(
        sdk,
        config: AuthConfig(onUnexpectedError: reported.add),
      );
      final users = auth.watchUser();
      final first = users.listen((_) {});
      final second = users.listen((_) {});
      addTearDown(first.cancel);
      addTearDown(second.cancel);
      await pumpEventQueue();
      sdk.changes.addError(FirebaseAuthException(code: 'internal-error'));
      await pumpEventQueue();

      expect(reported, hasLength(2));
    });

    test('a cancelled listener leaves nothing behind', () async {
      final subscription = auth.watchUser().listen(events.add);
      await pumpEventQueue();
      expect(sdk.changes.hasListener, isTrue);

      await subscription.cancel();

      expect(sdk.changes.hasListener, isFalse);
    });

    test(
      'one stream serves several listeners, one after another too',
      () async {
        final users = auth.watchUser();
        final first = users.listen((_) {});
        final second = users.listen(events.add);
        await pumpEventQueue();
        await first.cancel();
        await second.cancel();
        expect(events, hasLength(1));
        expect(sdk.changes.hasListener, isFalse);

        sdk.currentUser = StubUser();
        final again = users.listen(events.add);
        addTearDown(again.cancel);
        await pumpEventQueue();

        expect(events.last.dataOrNull, const FireUser(uid: 'u1'));
      },
    );

    test('is done when the SDK is', () async {
      final isDone = expectLater(
        auth.watchUser(),
        emitsInOrder([
          const FireSuccess<FireUser?, AuthError>(null),
          emitsDone,
        ]),
      );
      await pumpEventQueue();
      await sdk.changes.close();

      await isDone;
    });
  });

  group('signOut', () {
    test('ends the session', () async {
      sdk.currentUser = StubUser();

      final result = await auth.signOut();

      expect(result.isSuccess, isTrue);
      expect(auth.currentUser, isNull);
    });

    test('returns what goes wrong', () async {
      sdk.script.error = FirebaseAuthException(code: 'keychain-error');

      final result = await auth.signOut();

      expect(result.errorOrNull?.code, AuthErrorCode.unknown);
    });

    test('gives up when the platform does not answer', () {
      fakeAsync((async) {
        sdk.script.hangs = true;
        AuthResult<void>? result;
        unawaited(auth.signOut().then((value) => result = value));

        async.elapse(const Duration(seconds: 15));

        expect(result?.errorOrNull?.code, AuthErrorCode.timeout);
      });
    });
  });
}
