import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';

FirebaseException _sdk(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

/// A call that the server never answers.
Future<T> _never<T>() => Completer<T>().future;

/// The value of a future, or `null` while it is pending.
class _Probe<T> {
  _Probe(Future<T> future) {
    unawaited(future.then((result) => value = result));
  }

  T? value;
}

void main() {
  const readTimeout = Duration(seconds: 10);
  const writeTimeout = Duration(seconds: 5);
  const beforeTimeout = Duration(milliseconds: 1);

  group('read', () {
    const guard = FirestoreGuard(FireConfig());

    test('returns what the server answers', () async {
      // Counted, because the guard would swallow a `fail` in the callback.
      var cacheReads = 0;

      final result = await guard.read(
        () async => 1,
        cache: () async => ++cacheReads,
      );

      expect(result, const FireSuccess<int, FirestoreError>(1));
      expect(cacheReads, 0);
    });

    test('asks the cache once when the server does not answer in time', () {
      fakeAsync((async) {
        var cacheReads = 0;
        final read = _Probe(
          guard.read<int>(
            _never,
            cache: () async {
              cacheReads++;
              return 2;
            },
          ),
        );

        async.elapse(readTimeout - beforeTimeout);
        expect(read.value, isNull);
        expect(cacheReads, 0);

        async.elapse(beforeTimeout);
        expect(read.value, const FireSuccess<int, FirestoreError>(2));
        expect(cacheReads, 1);
      });
    });

    for (final (label, cache) in <(String, Future<int?> Function()?)>[
      ('has no answer', () async => null),
      ('fails', () async => throw _sdk('unavailable')),
      ('may not be asked', null),
    ]) {
      test('fails with timeout when the cache $label', () {
        fakeAsync((async) {
          final read = _Probe(guard.read<int>(_never, cache: cache));

          async.elapse(readTimeout);

          expect(read.value?.errorOrNull?.code, FirestoreErrorCode.timeout);
        });
      });
    }

    test('a cache that hangs does not block the timeout for ever', () {
      fakeAsync((async) {
        final read = _Probe(guard.read<int>(_never, cache: _never));

        async.elapse(readTimeout * 2);

        expect(read.value?.errorOrNull?.code, FirestoreErrorCode.timeout);
      });
    });

    test('an error of the server does not ask the cache', () async {
      var cacheReads = 0;

      final result = await guard.read<int>(
        () async => throw _sdk('permission-denied'),
        cache: () async => ++cacheReads,
      );

      expect(result.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
      expect(cacheReads, 0);
    });

    for (final code in ['aborted', 'unavailable']) {
      test('is repeated after $code', () {
        fakeAsync((async) {
          var attempts = 0;
          final read = _Probe(
            guard.read(() async {
              attempts++;
              if (attempts < 3) throw _sdk(code);
              return 1;
            }),
          );

          async.elapse(const Duration(milliseconds: 750));

          expect(attempts, 3);
          expect(read.value, const FireSuccess<int, FirestoreError>(1));
        });
      });
    }

    for (final code in ['permission-denied', 'not-found', 'internal']) {
      test('is not repeated after $code', () {
        fakeAsync((async) {
          var attempts = 0;
          final read = _Probe(
            guard.read<int>(() async {
              attempts++;
              throw _sdk(code);
            }),
          );

          async.elapse(const Duration(minutes: 1));

          expect(attempts, 1);
          expect(read.value?.isSuccess, isFalse);
        });
      });
    }

    test('follows the retry policy of the config', () async {
      const guard = FirestoreGuard(FireConfig(retry: RetryPolicy.none));
      var attempts = 0;

      await guard.read<int>(() async {
        attempts++;
        throw _sdk('unavailable');
      });

      expect(attempts, 1);
    });

    test('is not repeated after a timeout', () {
      fakeAsync((async) {
        var attempts = 0;
        final read = _Probe(
          guard.read<int>(() {
            attempts++;
            return _never();
          }),
        );

        async.elapse(const Duration(minutes: 1));

        expect(attempts, 1);
        expect(read.value?.errorOrNull?.code, FirestoreErrorCode.timeout);
      });
    });
  });

  group('transaction', () {
    const guard = FirestoreGuard(FireConfig());

    test('returns what the body returns', () async {
      expect(
        await guard.transaction(() async => 1),
        const FireSuccess<int, FirestoreError>(1),
      );
    });

    test('a timeout is a failure', () {
      fakeAsync((async) {
        final run = _Probe(guard.transaction<int>(_never));

        async.elapse(readTimeout - beforeTimeout);
        expect(run.value, isNull);

        async.elapse(beforeTimeout);
        expect(run.value?.errorOrNull?.code, FirestoreErrorCode.timeout);
      });
    });

    test('leaves the repeating to the SDK', () {
      fakeAsync((async) {
        var runs = 0;
        final run = _Probe(
          guard.transaction<int>(() async {
            runs++;
            throw _sdk('aborted');
          }),
        );

        async.elapse(const Duration(minutes: 1));

        expect(runs, 1);
        expect(run.value?.errorOrNull?.code, FirestoreErrorCode.aborted);
      });
    });
  });

  group('write', () {
    const guard = FirestoreGuard(FireConfig());

    test('is confirmed when the server answers in time', () async {
      final result = await guard.write(() async {});

      final receipt = result.dataOrNull;
      expect(receipt?.status, WriteStatus.confirmed);
      expect(receipt?.isConfirmed, isTrue);
      expect(
        await receipt?.settled,
        const FireSuccess<void, FirestoreError>(null),
      );
    });

    test('fails when the server rejects it in time', () async {
      final result = await guard.write(
        () async => throw _sdk('permission-denied'),
      );

      expect(result.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
    });

    test('fails when the SDK throws before sending', () async {
      final result = await guard.write(
        () => throw ArgumentError('not supported'),
      );

      expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
    });

    test('is queued when the server does not answer in time', () {
      fakeAsync((async) {
        final server = Completer<void>();
        final write = _Probe(guard.write(() => server.future));

        async.elapse(writeTimeout - beforeTimeout);
        expect(write.value, isNull);

        async.elapse(beforeTimeout);
        final receipt = write.value?.dataOrNull;
        expect(receipt?.status, WriteStatus.queued);
        expect(receipt?.isConfirmed, isFalse);

        final settled = _Probe(receipt!.settled);
        async.elapse(const Duration(days: 1));
        expect(settled.value, isNull);

        server.complete();
        async.flushMicrotasks();
        expect(settled.value, const FireSuccess<void, FirestoreError>(null));
      });
    });

    test('a late rejection reaches settled and nothing else', () {
      fakeAsync((async) {
        final unhandled = <Object>[];
        runZonedGuarded(() {
          final server = Completer<void>();
          final write = _Probe(guard.write(() => server.future));
          async.elapse(writeTimeout);

          server.completeError(_sdk('permission-denied'), StackTrace.current);
          async.flushMicrotasks();
          final settled = _Probe(write.value!.dataOrNull!.settled);
          async.flushMicrotasks();

          expect(
            settled.value?.errorOrNull?.code,
            FirestoreErrorCode.permissionDenied,
          );
        }, (error, _) => unhandled.add(error));

        expect(unhandled, isEmpty);
      });
    });

    test('is never repeated', () {
      fakeAsync((async) {
        var writes = 0;
        unawaited(
          guard.write(() async {
            writes++;
            throw _sdk('unavailable');
          }),
        );

        async.elapse(const Duration(minutes: 1));

        expect(writes, 1);
      });
    });
  });

  group('onUnexpectedError', () {
    test('gets the original error and stack once', () async {
      final reported = <FirestoreError>[];
      final guard = FirestoreGuard(FireConfig(onUnexpectedError: reported.add));
      final exception = _sdk('internal');
      final stack = StackTrace.fromString('the original stack');

      final result = await guard.read<int>(
        () => Future.error(exception, stack),
      );

      expect(reported, [same(result.errorOrNull)]);
      expect(reported.single.cause, same(exception));
      expect('${reported.single.stackTrace}', contains('the original stack'));
    });

    test('is not called for an error of normal use', () async {
      final reported = <FirestoreError>[];
      final guard = FirestoreGuard(
        FireConfig(retry: RetryPolicy.none, onUnexpectedError: reported.add),
      );

      for (final code in ['permission-denied', 'unavailable', 'not-found']) {
        await guard.read<int>(() async => throw _sdk(code));
        await guard.write(() async => throw _sdk(code));
        await guard.transaction<int>(() async => throw _sdk(code));
      }

      expect(reported, isEmpty);
    });

    test('hears about writes and transactions, with their stacks', () async {
      final reported = <FirestoreError>[];
      final guard = FirestoreGuard(FireConfig(onUnexpectedError: reported.add));

      await guard.write(
        () => Future.error(_sdk('internal'), StackTrace.fromString('a write')),
      );
      await guard.transaction<int>(
        () => Future.error(
          _sdk('internal'),
          StackTrace.fromString('a transaction'),
        ),
      );

      expect(reported.map((error) => '${error.stackTrace}'), [
        contains('a write'),
        contains('a transaction'),
      ]);
    });

    test('hears about a late failure too', () {
      fakeAsync((async) {
        final reported = <FirestoreError>[];
        final guard = FirestoreGuard(
          FireConfig(onUnexpectedError: reported.add),
        );
        final server = Completer<void>();
        unawaited(guard.write(() => server.future));
        async.elapse(writeTimeout);
        expect(reported, isEmpty);

        server.completeError(_sdk('internal'), StackTrace.current);
        async.flushMicrotasks();

        expect(reported.single.code, FirestoreErrorCode.unknown);
      });
    });

    for (final (label, listener) in <(String, void Function(FirestoreError))>[
      ('throws', (_) => throw StateError('broken listener')),
      (
        'fails later',
        (_) async {
          await Future<void>.delayed(Duration.zero);
          throw StateError('broken listener');
        },
      ),
    ]) {
      test('a listener that $label changes nothing', () async {
        final unhandled = <Object>[];
        await runZonedGuarded(() async {
          final guard = FirestoreGuard(FireConfig(onUnexpectedError: listener));

          final result = await guard.read<int>(
            () async => throw _sdk('internal'),
          );
          await pumpEventQueue();

          expect(result.errorOrNull?.code, FirestoreErrorCode.unknown);
        }, (error, _) => unhandled.add(error));

        expect(unhandled, isEmpty);
      });
    }
  });
}
