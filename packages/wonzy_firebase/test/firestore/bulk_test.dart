// What was written shows in the next read.
// ignore_for_file: unused_result

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart'
    show FirebaseFirestore, GetOptions, Source;
import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';

import '../support/firestore_stubs.dart';

void main() {
  SoftDeleteCollectionRef<String> thingsOf(
    FirebaseFirestore db, {
    FireConfig config = const FireConfig(retry: RetryPolicy.none),
  }) => SoftDeleteCollectionRef<String>(
    WonzyFire(db, config: config),
    path: 'things',
    fromDoc: (doc) => throw StateError('A bulk write reads no model.'),
    toMap: (_) => {},
  );

  Future<void> fill(FirebaseFirestore db, int count) => Future.wait([
    for (var i = 0; i < count; i++)
      db.collection('things').doc('$i'.padLeft(4, '0')).set({
        'n': i,
        'isDeleted': i.isOdd,
        'deletedBy': i.isOdd ? 'old' : null,
      }),
  ]);

  group('with documents', () {
    late FakeFirebaseFirestore db;
    late SoftDeleteCollectionRef<String> things;

    setUp(() async {
      db = FakeFirebaseFirestore();
      things = thingsOf(db);
      await fill(db, 6);
    });

    Future<Map<Object?, Object?>> saved(String field) async => {
      for (final doc in (await db.collection('things').get()).docs)
        doc.data()['n']: doc.data()[field],
    };

    test('updateAll changes what matches, and nothing else', () async {
      final result = await things
          .where((f) => f['n'].isGreaterThan(1))
          .updateAll((f) => [f['note'].set('x')]);

      expect(result.dataOrNull?.count, 2);
      expect(result.dataOrNull?.isConfirmed, isTrue);
      expect(await saved('note'), {
        for (var i = 0; i < 6; i++) i: i == 2 || i == 4 ? 'x' : null,
      });
      expect((await saved('updatedAt'))[2], isNotNull);
    });

    test('a document that matches again is not changed twice', () async {
      final result = await things
          .orderBy((f) => f['n'].ascending())
          .updateAll((f) => [f['n'].increment(100)]);

      expect(result.dataOrNull?.count, 3);
      expect(
        (await saved('n')).keys,
        unorderedEquals([100, 1, 102, 3, 104, 5]),
      );
    });

    test('softDeleteAll leaves deleted documents as they are', () async {
      final result = await things
          .where((f) => f['n'].isLessThan(4))
          .orderBy((f) => f['n'].ascending())
          .limit(5)
          .softDeleteAll(actorId: 'me');

      expect(result.dataOrNull?.count, 2);
      expect(await saved('deletedBy'), {
        0: 'me',
        1: 'old',
        2: 'me',
        3: 'old',
        4: null,
        5: 'old',
      });
    });

    test('restoreAll brings back what matches in the trash', () async {
      final result = await things
          .onlyDeleted()
          .where((f) => f['n'].isLessThan(4))
          .orderBy((f) => f['n'].descending())
          .limit(1)
          .restoreAll();

      expect(result.dataOrNull?.count, 1);
      expect(await saved('isDeleted'), {
        for (var i = 0; i < 6; i++) i: i.isOdd && i != 3,
      });
    });

    test('limitToLast takes the end of the list', () async {
      await things
          .orderBy((f) => f['n'].ascending())
          .limitToLast(1)
          .softDeleteAll(actorId: 'me');
      await things
          .onlyDeleted()
          .orderBy((f) => f['n'].ascending())
          .limitToLast(1)
          .restoreAll();

      expect(await saved('deletedBy'), {
        0: null,
        1: 'old',
        2: null,
        3: 'old',
        4: 'me',
        5: null,
      });
    });

    test('hardDeleteAll empties the trash', () async {
      final result = await things.onlyDeleted().hardDeleteAll();

      expect(result.dataOrNull?.count, 3);
      expect((await saved('n')).keys, [0, 2, 4]);
    });

    test('nothing to write is a success', () async {
      final result = await things
          .where((f) => f['n'].isGreaterThan(100))
          .hardDeleteAll();

      expect(result.dataOrNull?.count, 0);
      expect(result.dataOrNull?.isConfirmed, isTrue);
      expect((await result.dataOrNull!.settled).isSuccess, isTrue);
      expect('${result.dataOrNull}', 'BulkReceipt(0, confirmed)');
    });

    test('a document in memory is read again afterwards', () async {
      final cached = SoftDeleteCollectionRef<Object>(
        WonzyFire(db),
        path: 'things',
        fromDoc: (doc) => doc.data['note'] ?? 'none',
        toMap: (_) => {},
        cache: const FireCache(),
      );
      expect((await cached.get('0000')).dataOrNull, 'none');

      await cached.updateAll((f) => [f['note'].set('x')]);

      expect((await cached.get('0000')).dataOrNull, 'x');
    });

    final bad =
        <
          String,
          Future<FirestoreResult<BulkReceipt>> Function(
            SoftDeleteCollectionRef<String>,
          )
        >{
          'no change': (things) => things.updateAll((f) => []),
          'a meta field': (things) =>
              things.updateAll((f) => [f['isDeleted'].set(true)]),
          'no actor': (things) => things.softDeleteAll(actorId: ' '),
          'a bad limit': (things) => things.limit(0).hardDeleteAll(),
        };
    for (final MapEntry(key: label, value: call) in bad.entries) {
      test('$label fails before anything is read', () async {
        final empty = thingsOf(
          StubFirestore(
            onCollection: () =>
                RecordingCollection([], [], error: StateError('read')),
          ),
        );

        final result = await call(empty);

        expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
      });
    }
  });

  group('with more than one batch', () {
    /// Live documents have even numbers.
    Future<StubFirestore> stubWith(
      int count, {
      required Future<void> Function(int batch) onCommit,
    }) async {
      var batch = 0;
      final db = StubFirestore(onCommit: () => onCommit(batch++));
      await fill(db, count);
      return db;
    }

    test('each holds up to 500 documents', () async {
      final db = await stubWith(2002, onCommit: (_) async {});

      final result = await thingsOf(db).hardDeleteAll();

      expect(db.batches.map((batch) => batch.writes), [500, 500, 1]);
      expect(result.dataOrNull?.count, 1001);
    });

    test('the one that fails is the last, and the error counts', () async {
      final db = await stubWith(
        3000,
        onCommit: (batch) async {
          if (batch == 1) throw sdkError('permission-denied', 'no');
        },
      );

      final result = await thingsOf(db).hardDeleteAll();

      expect(db.batches, hasLength(2));
      final error = result.errorOrNull!;
      expect(error.code, FirestoreErrorCode.permissionDenied);
      expect(error.writtenCount, 500);
      expect(error.cause, isNotNull);
      expect(error.stackTrace, isNotNull);
      expect('$error', contains('written: 500'));
    });

    test('the next one waits for the one before', () async {
      final first = Completer<void>();
      final db = await stubWith(
        2000,
        onCommit: (batch) => batch == 0 ? first.future : Future.value(),
      );

      final result = thingsOf(db).hardDeleteAll();
      await pumpEventQueue();
      expect(db.batches, hasLength(1));
      first.complete();

      expect((await result).dataOrNull?.count, 1000);
      expect(db.batches, hasLength(2));
    });

    /// Writes three batches, whose [answers] do not come in time.
    BulkReceipt queue(FakeAsync async, List<Completer<void>> answers) {
      late StubFirestore db;
      unawaited(
        stubWith(
          3000,
          onCommit: (batch) => answers[batch].future,
        ).then((value) => db = value),
      );
      async.flushMicrotasks();

      BulkReceipt? receipt;
      unawaited(
        thingsOf(
          db,
        ).hardDeleteAll().then((result) => receipt = result.dataOrNull),
      );
      async.elapse(const FireConfig().writeTimeout);

      expect(db.batches, hasLength(3));
      return receipt!;
    }

    test('a queued one sends the others to the queue at once', () {
      fakeAsync((async) {
        final answers = [for (var i = 0; i < 3; i++) Completer<void>()];
        final receipt = queue(async, answers);
        expect(receipt.status, WriteStatus.queued);
        expect(receipt.count, 1500);

        FirestoreResult<void>? settled;
        unawaited(receipt.settled.then((result) => settled = result));
        answers[0].complete();
        answers[1].completeError(sdkError('permission-denied'));
        async.flushMicrotasks();
        expect(settled, isNull);
        answers[2].complete();
        async.flushMicrotasks();

        expect(settled?.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
        expect(settled?.errorOrNull?.writtenCount, 1000);
      });
    });

    test('the first failure is the answer, however late it comes', () {
      fakeAsync((async) {
        final answers = [for (var i = 0; i < 3; i++) Completer<void>()];
        FirestoreResult<void>? settled;
        unawaited(
          queue(async, answers).settled.then((result) => settled = result),
        );
        async.elapse(const Duration(days: 1));
        answers[0].complete();
        answers[1].completeError(sdkError('not-found'));
        async.flushMicrotasks();
        expect(settled, isNull);

        answers[2].completeError(sdkError('permission-denied'));
        async.flushMicrotasks();
        expect(settled?.errorOrNull?.code, FirestoreErrorCode.notFound);
        expect(settled?.errorOrNull?.writtenCount, 500);
      });
    });
  });

  test('the documents are read from the server, in parts', () async {
    final options = <GetOptions>[];
    final parts = [
      [for (var i = 0; i < 500; i++) StubSnapshot({}, id: '$i')],
      [StubSnapshot({}, id: '499'), StubSnapshot({}, id: '500')],
    ];
    final query = StubQuery(
      onGet: (option) async {
        options.add(option);
        return StubQuerySnapshot(parts[options.length - 1]);
      },
    );

    final result = await FirestoreReader(
      const FirestoreGuard(FireConfig()),
    ).references(query, isLimited: false, path: 'clubs');

    expect(query.calls, ['limit 500', 'after 499', 'limit 500']);
    expect(options.map((option) => option.source), everyElement(Source.server));
    // One of them moved between the two reads.
    expect(result.dataOrNull?.map((ref) => ref.path), [
      for (var i = 0; i <= 500; i++) 'clubs/$i',
    ]);
  });

  test('a part needs the orders that Firestore adds itself', () async {
    final calls = <String>[];
    final db = StubFirestore(
      onCollection: () => RecordingCollection(calls, []),
    );

    await thingsOf(db).where((f) => f['n'].isNotEqualTo(1)).hardDeleteAll();

    expect(calls, ['n up', 'limit 500']);
  });

  test('a limit of the caller is not replaced', () async {
    final calls = <String>[];
    final db = StubFirestore(
      onCollection: () => RecordingCollection(calls, []),
    );

    await thingsOf(db).limit(2).hardDeleteAll();

    expect(calls, ['limit 2']);
  });

  test('offline nothing is written', () async {
    final db = StubFirestore(
      onCollection: () =>
          RecordingCollection([], [], error: sdkError('unavailable')),
    );

    final result = await thingsOf(db).hardDeleteAll();

    expect(result.errorOrNull?.code, FirestoreErrorCode.unavailable);
    expect(db.batches, isEmpty);
  });
}
