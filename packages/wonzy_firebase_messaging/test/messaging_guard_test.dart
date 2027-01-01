import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_messaging/src/messaging_guard.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';

/// A call that nobody ever answers.
Future<int> _never() => Completer<int>().future;

void main() {
  const guard = MessagingGuard(MessagingConfig());

  test('returns what the SDK answers', () async {
    const success = FireSuccess<int, MessagingError>(1);

    expect(await guard.run(() async => 1), success);
    expect(await guard.runWithUser(() async => 1), success);
  });

  test('turns an error into a failure, also one without a future', () async {
    final late = await guard.run<int>(() async => throw UnsupportedError(''));
    final early = await guard.run<int>(() => throw UnsupportedError(''));

    expect(late.errorOrNull?.code, MessagingErrorCode.unsupportedPlatform);
    expect(early.errorOrNull?.code, MessagingErrorCode.unsupportedPlatform);
  });

  test('fails with timeout when there is no answer in time', () {
    fakeAsync((async) {
      MessagingResult<int>? result;
      unawaited(guard.run(_never).then((value) => result = value));

      async.elapse(const Duration(seconds: 15) - const Duration(seconds: 1));
      expect(result, isNull);

      async.elapse(const Duration(seconds: 1));
      expect(result?.errorOrNull?.code, MessagingErrorCode.timeout);
    });
  });

  test('waits for the user without a limit', () {
    fakeAsync((async) {
      MessagingResult<int>? result;
      unawaited(guard.runWithUser(_never).then((value) => result = value));

      async.elapse(const Duration(hours: 1));

      expect(result, isNull);
    });
  });

  group('onUnexpectedError', () {
    test('gets unexpected errors only, with the original stack', () async {
      final reported = <MessagingError>[];
      final guard = MessagingGuard(
        MessagingConfig(onUnexpectedError: reported.add),
      );
      final stack = StackTrace.fromString('the original stack');

      await guard.run<int>(() async => throw UnsupportedError(''));
      expect(reported, isEmpty);

      final result = await guard.run<int>(
        () => Error.throwWithStackTrace(StateError('odd'), stack),
      );
      expect(reported.single, same(result.errorOrNull));
      expect('${reported.single.stackTrace}', contains('the original stack'));
    });

    test('may throw, now or later', () async {
      for (final listener in <void Function(MessagingError)>[
        (_) => throw StateError('now'),
        (_) async => throw StateError('later'),
      ]) {
        final guard = MessagingGuard(
          MessagingConfig(onUnexpectedError: listener),
        );

        final result = await guard.run<int>(() async => throw StateError('x'));
        await pumpEventQueue();

        expect(result.errorOrNull?.code, MessagingErrorCode.unknown);
      }
    });
  });
}
