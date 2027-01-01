import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/deleted_filter.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/meta_fields.dart'
    show MetaPayloads;
import 'package:wonzy_firebase/src/firestore/transaction_runner.dart';
import 'package:wonzy_firebase/src/firestore/write_payloads.dart';

import '../support/firestore_stubs.dart';

enum _Refusal { full }

int _count(FireDoc doc) => doc.data['count']! as int;

void main() {
  const timeout = Duration(seconds: 10);
  final payloads = WritePayloads(
    MetaPayloads(const MetaFields()),
    softDelete: true,
  );
  final clubs = FakeFirebaseFirestore().collection('clubs');
  late List<String> written;
  late List<FirestoreError> reported;
  late StubTransaction transaction;

  TransactionRunner runnerFor(FirebaseFirestore db) {
    final guard = FirestoreGuard(FireConfig(onUnexpectedError: reported.add));
    return TransactionRunner(
      db,
      guard,
      written.add,
      timeout: timeout,
      maxAttempts: 2,
    );
  }

  /// Runs a body once with [transaction].
  TransactionRunner once() =>
      runnerFor(StubFirestore(onTransaction: (body, _) => body(transaction)));

  setUp(() {
    written = [];
    reported = [];
    transaction = StubTransaction({
      'clubs/a': StubDocumentSnapshot({'count': 1, 'isDeleted': false}),
      'clubs/deleted': StubDocumentSnapshot({'count': 2, 'isDeleted': true}),
      'clubs/broken': StubDocumentSnapshot({'count': 'x'}, id: 'broken'),
    });
  });

  test('reads, then writes, and returns the value of the body', () async {
    final result = await once().run((tx) async {
      final count = await tx.get(clubs, 'a', _count);
      tx
        ..update(clubs, 'a', payloads, {'count': count! + 1})
        ..set(clubs, 'b', payloads, {})
        ..hardDelete(clubs, 'c');
      return count + 1;
    });

    expect(result, const FireSuccess<int, FirestoreError>(2));
    expect(transaction.writes.map((write) => write.$1), [
      'clubs/a',
      'clubs/b',
      'clubs/c',
    ]);
    expect(transaction.writes.first.$2, {
      'count': 2,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    expect(written, ['clubs/a', 'clubs/b', 'clubs/c']);
  });

  test('the SDK hears how often it may try', () async {
    final db = StubFirestore(onTransaction: (body, _) => body(transaction));

    await runnerFor(db).run((tx) async {});

    expect(db.maxAttempts, 2);
  });

  test('the transaction of the SDK is there while the body runs', () async {
    late TransactionScope leaked;
    final result = await once().run((tx) async {
      leaked = tx;
      tx.native.set(clubs.doc('native'), {'count': 1});
    });

    expect(result.isSuccess, isTrue);
    expect(transaction.writes.single.$1, 'clubs/native');
    expect(written, isEmpty);
    expect(() => leaked.native, throwsStateError);
  });

  test('a missing or deleted document is null', () async {
    const exclude = DeletedFilter('isDeleted', DeletedDocuments.exclude);

    final result = await once().run(
      (tx) async => [
        await tx.get(clubs, 'missing', _count),
        await tx.get(clubs, 'deleted', _count, filter: exclude),
        await tx.get(clubs, 'deleted', _count),
      ],
    );

    expect(result.dataOrNull, [null, null, 2]);
  });

  test('a document that does not fit stops it with the path', () async {
    final result = await once().run((tx) => tx.get(clubs, 'broken', _count));

    expect(result.errorOrNull?.code, FirestoreErrorCode.parse);
    expect(result.errorOrNull?.path, 'clubs/broken');
    expect(reported, hasLength(1));
  });

  test('the reason of an abort arrives as the same object', () async {
    final result = await once().run<int>((tx) async {
      await tx.get(clubs, 'a', _count);
      throw const TransactionAbort(_Refusal.full);
    });

    expect(result.errorOrNull?.code, FirestoreErrorCode.abortedByCaller);
    expect(result.errorOrNull?.reason, same(_Refusal.full));
    expect(transaction.writes, isEmpty);
    expect(reported, isEmpty);
  });

  test('it arrives even when the SDK reports something else', () async {
    // The web SDK wraps the error, and Android can answer first.
    final result = await runnerFor(
      StubFirestore(
        onTransaction: (body, _) async {
          try {
            return await body(transaction);
          } on Object {
            throw sdkError('unknown', 'Dart exception thrown from converted');
          }
        },
      ),
    ).run<int>((_) => throw const TransactionAbort(_Refusal.full));

    expect(result.errorOrNull?.reason, same(_Refusal.full));
  });

  test('an error of the commit is the error of the SDK', () async {
    final result = await runnerFor(
      StubFirestore(
        onTransaction: (body, _) async {
          await body(transaction);
          throw sdkError('permission-denied');
        },
      ),
    ).run((tx) async => tx.hardDelete(clubs, 'a'));

    expect(result.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
  });

  test('a problem of an earlier attempt does not count', () async {
    final result =
        await runnerFor(
          StubFirestore(
            onTransaction: (body, _) async {
              try {
                await body(StubTransaction());
              } on Object {
                return body(transaction);
              }
              return null;
            },
          ),
        ).run((tx) async {
          final count = await tx.get(clubs, 'a', _count);
          if (count == null) throw sdkError('aborted');
          return count;
        });

    expect(result, const FireSuccess<int, FirestoreError>(1));
  });

  test('a bad write stops it, even when it is caught', () async {
    final result = await once().run((tx) async {
      try {
        tx.update(clubs, 'a', payloads, {});
      } on FirestoreError {
        // Ignored on purpose.
      }
      return 1;
    });

    expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
  });

  test('a read after a write is a StateError', () async {
    await expectLater(
      once().run((tx) async {
        tx.hardDelete(clubs, 'b');
        return tx.get(clubs, 'a', _count);
      }),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('before'),
        ),
      ),
    );
  });

  test('a StateError of the caller is a failure, not a crash', () async {
    final result = await once().run((_) async => <int>[].first);

    expect(result.errorOrNull?.code, FirestoreErrorCode.unknown);
    expect(result.errorOrNull?.cause, isStateError);
  });

  test('a write that was not awaited is a StateError', () async {
    late TransactionScope leaked;
    await once().run((tx) async => leaked = tx);

    expect(() => leaked.hardDelete(clubs, 'a'), throwsStateError);
    expect(transaction.writes, isEmpty);
  });

  test('a body that is late cannot write any more', () {
    fakeAsync((async) {
      Duration? given;
      final gate = Completer<void>();
      FirestoreResult<int>? result;
      unawaited(
        runnerFor(
              StubFirestore(
                onTransaction: (body, timeout) {
                  given = timeout;
                  return body(transaction);
                },
              ),
            )
            .run((tx) async {
              await gate.future;
              tx.hardDelete(clubs, 'a');
              return 1;
            })
            .then((value) => result = value),
      );
      async.elapse(timeout);
      expect(result?.errorOrNull?.code, FirestoreErrorCode.timeout);
      expect(given, timeout);

      gate.complete();
      async.flushMicrotasks();

      expect(transaction.writes, isEmpty);
    });
  });

  test('the SDK cannot start the body again when nobody waits', () {
    fakeAsync((async) {
      var runs = 0;
      final conflict = Completer<void>();
      FirestoreResult<int>? result;
      unawaited(
        runnerFor(
              StubFirestore(
                onTransaction: (body, _) async {
                  await body(StubTransaction());
                  await conflict.future;
                  return body(transaction);
                },
              ),
            )
            .run((tx) async {
              runs++;
              tx.hardDelete(clubs, 'a');
              return 1;
            })
            .then((value) => result = value),
      );
      async.elapse(timeout);
      expect(result?.errorOrNull?.code, FirestoreErrorCode.timeout);

      conflict.complete();
      async.flushMicrotasks();

      expect(runs, 1);
      expect(transaction.writes, isEmpty);
    });
  });

  test('a read that fails throws a FirestoreError and stops it', () async {
    Object? caught;
    final result =
        await runnerFor(
          StubFirestore(
            onTransaction: (body, _) =>
                body(StubTransaction({}, sdkError('permission-denied'))),
          ),
        ).run((tx) async {
          try {
            await tx.get(clubs, 'a', _count);
          } on FirestoreError catch (error) {
            caught = error.code;
          }
          tx.hardDelete(clubs, 'b');
        });

    expect(caught, FirestoreErrorCode.permissionDenied);
    expect(result.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
  });

  test('a commit that is late announces its documents when it ends', () {
    fakeAsync((async) {
      final server = Completer<void>();
      unawaited(
        runnerFor(
          StubFirestore(
            onTransaction: (body, _) async {
              final value = await body(transaction);
              await server.future;
              return value;
            },
          ),
        ).run((tx) async => tx.hardDelete(clubs, 'a')),
      );
      async.elapse(timeout * 2);
      expect(written, isEmpty);

      server.complete();
      async.flushMicrotasks();

      expect(written, ['clubs/a']);
    });
  });
}
