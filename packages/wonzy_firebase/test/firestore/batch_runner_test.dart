import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/batch_runner.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/meta_fields.dart'
    show MetaPayloads;
import 'package:wonzy_firebase/src/firestore/write_payloads.dart';
import 'package:wonzy_firebase/src/firestore/write_scope.dart';

import '../support/firestore_stubs.dart';

void main() {
  final payloads = WritePayloads(
    MetaPayloads(const MetaFields()),
    softDelete: true,
  );
  late FakeFirebaseFirestore db;
  late CollectionReference<Json> clubs;
  late List<String> written;
  late List<FirestoreError> reported;
  late BatchRunner runner;

  BatchRunner runnerFor(FirebaseFirestore db) => BatchRunner(
    db,
    FirestoreGuard(FireConfig(onUnexpectedError: reported.add)),
    written.add,
  );

  setUp(() {
    db = FakeFirebaseFirestore();
    clubs = db.collection('clubs');
    written = [];
    reported = [];
    runner = runnerFor(db);
  });

  test('every kind of write is applied', () async {
    for (final id in ['updated', 'deleted', 'restored', 'removed']) {
      await clubs.doc(id).set({'name': id, 'isDeleted': id == 'restored'});
    }
    late String added;

    final result = await runner.run((batch) {
      added = batch.add(clubs, payloads, {'name': 'added'});
      batch
        ..set(clubs, 'set', payloads, {'name': 'set'})
        ..update(clubs, 'updated', payloads, {'name': 'new'})
        ..softDelete(clubs, 'deleted', payloads, actorId: 'u1')
        ..restore(clubs, 'restored', payloads)
        ..hardDelete(clubs, 'removed');
    });

    expect(result.dataOrNull?.status, WriteStatus.confirmed);
    final saved = {
      for (final doc in (await clubs.get()).docs) doc.id: doc.data(),
    };
    expect(saved.keys.toSet(), {
      added,
      'set',
      'updated',
      'deleted',
      'restored',
    });
    expect(saved[added], containsPair('name', 'added'));
    expect(saved['set'], containsPair('isDeleted', false));
    expect(saved['updated'], containsPair('name', 'new'));
    expect(saved['deleted'], containsPair('deletedBy', 'u1'));
    expect(saved['restored'], containsPair('isDeleted', false));
    expect(written.toSet(), {
      for (final id in [
        added,
        'set',
        'updated',
        'deleted',
        'restored',
        'removed',
      ])
        'clubs/$id',
    });
  });

  test('500 writes are sent', () async {
    final stub = StubFirestore();

    final result = await runnerFor(stub).run((batch) {
      for (var i = 0; i < 500; i++) {
        batch.set(clubs, 'd$i', payloads, {});
      }
    });

    expect(result.isSuccess, isTrue);
    expect(stub.batches.single.writes, 500);
    expect(stub.batches.single.commits, 1);
  });

  test('501 writes fail before anything is sent', () async {
    final stub = StubFirestore();

    final result = await runnerFor(stub).run((batch) {
      for (var i = 0; i < 501; i++) {
        batch.set(clubs, 'd$i', payloads, {});
      }
    });

    expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
    expect(result.errorOrNull?.message, contains('500'));
    expect(stub.batches.single.commits, 0);
    expect(written, isEmpty);
  });

  final badWrites = <String, void Function(BatchScope batch)>{
    'an invalid id': (batch) => batch.set(clubs, 'a/b', payloads, {}),
    'an empty update': (batch) => batch.update(clubs, 'a', payloads, {}),
    'a meta field': (batch) =>
        batch.update(clubs, 'a', payloads, {'isDeleted': true}),
    'nobody as the actor': (batch) =>
        batch.softDelete(clubs, 'a', payloads, actorId: ''),
  };
  for (final MapEntry(key: label, value: write) in badWrites.entries) {
    test('$label poisons the batch, even when it is caught', () async {
      final stub = StubFirestore();

      final result = await runnerFor(stub).run((batch) {
        batch.set(clubs, 'good', payloads, {});
        try {
          write(batch);
        } on FirestoreError {
          // Ignored on purpose.
        }
        batch.set(clubs, 'good too', payloads, {});
      });

      expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
      expect(stub.batches.single.commits, 0);
      expect(written, isEmpty);
      expect(reported, [same(result.errorOrNull)]);
    });
  }

  test('an exception of the body commits nothing', () async {
    final stub = StubFirestore();
    const reason = 'full';

    final aborted = await runnerFor(stub).run((batch) {
      batch.set(clubs, 'a', payloads, {});
      throw const TransactionAbort(reason);
    });
    final broken = await runnerFor(stub).run((batch) {
      batch.set(clubs, 'a', payloads, {});
      throw const FormatException('broken');
    });

    expect(aborted.errorOrNull?.code, FirestoreErrorCode.abortedByCaller);
    expect(aborted.errorOrNull?.reason, same(reason));
    expect(broken.errorOrNull?.code, FirestoreErrorCode.unknown);
    expect(stub.batches.map((batch) => batch.commits), [0, 0]);
  });

  for (final (label, body) in <(String, void Function(BatchScope))>[
    ('async', (batch) async => batch.set(clubs, 'a', payloads, {})),
    (
      'async and broken',
      (batch) async => throw StateError('must not become unhandled'),
    ),
  ]) {
    test('a body that is $label is rejected', () async {
      final stub = StubFirestore();

      final result = await runnerFor(stub).run(body);
      await pumpEventQueue();

      expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
      expect(result.errorOrNull?.message, contains('async'));
      expect(stub.batches.single.commits, 0);
    });
  }

  test('an empty batch is a success and sends nothing', () async {
    final stub = StubFirestore();

    final result = await runnerFor(stub).run((_) {});

    expect(result.dataOrNull?.status, WriteStatus.confirmed);
    expect((await result.dataOrNull?.settled)?.isSuccess, isTrue);
    expect(stub.batches.single.commits, 0);
  });

  test('a batch that only the batch of the SDK wrote to is sent', () async {
    await clubs.doc('a').set({'name': 'Go'});

    final result = await runner.run(
      (batch) => batch.native.set(clubs.doc('a'), {
        'visits': FieldValue.increment(1),
      }, SetOptions(merge: true)),
    );

    expect(result.dataOrNull?.status, WriteStatus.confirmed);
    expect((await clubs.doc('a').get()).data(), {'name': 'Go', 'visits': 1});
    expect(written, isEmpty);
  });

  test('using the batch after its body is a StateError', () async {
    late BatchScope leaked;
    await runner.run((batch) => leaked = batch);

    expect(() => leaked.hardDelete(clubs, 'a'), throwsStateError);
    expect(() => leaked.native, throwsStateError);
  });

  test('a batch without an answer is queued and can be rejected later', () {
    fakeAsync((async) {
      final server = Completer<void>();
      FirestoreResult<WriteReceipt>? result;
      FirestoreResult<void>? settled;
      unawaited(
        runnerFor(StubFirestore(onCommit: () => server.future))
            .run((batch) => batch.set(clubs, 'a', payloads, {}))
            .then((value) => result = value),
      );
      async.elapse(const Duration(seconds: 5));

      expect(result?.dataOrNull?.status, WriteStatus.queued);
      expect(written, ['clubs/a']);

      unawaited(result!.dataOrNull!.settled.then((value) => settled = value));
      server.completeError(sdkError('permission-denied'), StackTrace.current);
      async.flushMicrotasks();

      expect(settled?.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
      expect(written, ['clubs/a', 'clubs/a']);
    });
  });
}
