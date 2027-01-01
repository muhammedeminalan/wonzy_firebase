import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_writer.dart';
import 'package:wonzy_firebase/src/firestore/meta_fields.dart'
    show MetaPayloads;
import 'package:wonzy_firebase/src/firestore/write_payloads.dart';

import '../support/firestore_stubs.dart';

void main() {
  final payloads = WritePayloads(
    MetaPayloads(const MetaFields()),
    softDelete: true,
  );
  late List<String> written;
  late FirestoreWriter writer;

  setUp(() {
    written = [];
    writer = FirestoreWriter(const FirestoreGuard(FireConfig()), written.add);
  });

  test('set creates the document or replaces it', () async {
    final db = FakeFirebaseFirestore();
    await db.doc('clubs/a').set({'name': 'Old', 'extra': 1});

    final result = await writer.set(db.collection('clubs'), 'a', payloads, {
      'name': 'Chess',
    });

    expect(result.dataOrNull?.status, WriteStatus.confirmed);
    final saved = (await db.doc('clubs/a').get()).data();
    expect(saved?.keys.toSet(), {
      'name',
      'createdAt',
      'updatedAt',
      'isDeleted',
      'deletedAt',
      'deletedBy',
    });
    expect(saved, containsPair('name', 'Chess'));
  });

  test('add returns the id of the new document', () async {
    final db = FakeFirebaseFirestore();

    final result = await writer.add(db.collection('clubs'), payloads, {
      'name': 'Chess',
    });

    final id = result.dataOrNull?.id;
    expect(id, isNotEmpty);
    expect('${result.dataOrNull}', 'AddReceipt($id, confirmed)');
    final saved = await db.collection('clubs').get();
    expect(saved.docs.single.id, id);
    expect(saved.docs.single.data(), containsPair('name', 'Chess'));
  });

  test('update changes the given fields only', () async {
    final db = FakeFirebaseFirestore();
    await db.doc('clubs/a').set({
      'name': 'Old',
      'address': {'city': 'Ankara', 'zip': '06'},
    });

    final result = await writer.update(db.collection('clubs'), 'a', payloads, {
      'name': 'Chess',
      'address.city': 'Izmir',
    });

    expect(result.isSuccess, isTrue);
    final saved = (await db.doc('clubs/a').get()).data();
    expect(saved, containsPair('name', 'Chess'));
    expect(saved, containsPair('address', {'city': 'Izmir', 'zip': '06'}));
    expect(saved, contains('updatedAt'));
  });

  test('update of a missing document is notFound', () async {
    final result = await writer.update(
      FakeFirebaseFirestore().collection('clubs'),
      'a',
      payloads,
      {'name': 'Chess'},
    );

    expect(result.errorOrNull?.code, FirestoreErrorCode.notFound);
  });

  test('bad input is invalid before anything is sent', () async {
    final collection = StubCollection(
      StubDocument(onWrite: (_) => fail('the SDK must not be called')),
    );

    final results = [
      await writer.set(collection, '', payloads, {'name': 'Chess'}),
      await writer.update(collection, 'a/b', payloads, {'name': 'Chess'}),
      await writer.update(collection, 'a', payloads, {}),
      await writer.update(collection, 'a', payloads, {'isDeleted': true}),
    ];

    expect(
      results.map((result) => result.errorOrNull?.code),
      everyElement(FirestoreErrorCode.invalidArgument),
    );
    expect(written, isEmpty);
  });

  test('add returns the id even when the write is queued', () {
    fakeAsync((async) {
      AddReceipt? receipt;
      unawaited(
        writer
            .add(
              StubCollection(
                StubDocument(onWrite: (_) => Completer<void>().future),
              ),
              payloads,
              {'name': 'Chess'},
            )
            .then((result) => receipt = result.dataOrNull),
      );

      async.elapse(const Duration(seconds: 5));

      expect(receipt?.id, 'a');
      expect(receipt?.status, WriteStatus.queued);
    });
  });

  test('a write that is rejected later tells it through settled', () {
    fakeAsync((async) {
      final server = Completer<void>();
      AddReceipt? receipt;
      FirestoreResult<void>? settled;
      unawaited(
        writer
            .add(
              StubCollection(StubDocument(onWrite: (_) => server.future)),
              payloads,
              {'name': 'Chess'},
            )
            .then((result) => receipt = result.dataOrNull),
      );
      async.elapse(const Duration(seconds: 5));
      unawaited(receipt!.settled.then((result) => settled = result));

      server.completeError(sdkError('permission-denied'), StackTrace.current);
      async.flushMicrotasks();

      expect(settled?.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
    });
  });

  for (final (label, answer) in <(String, void Function(Completer<void>))>[
    ('confirms', (server) => server.complete()),
    ('rejects', (server) => server.completeError(sdkError('not-found'))),
  ]) {
    test('the path is announced at the start and when the server $label', () {
      fakeAsync((async) {
        final server = Completer<void>();
        unawaited(
          writer.update(
            StubCollection(StubDocument(onWrite: (_) => server.future)),
            'a',
            payloads,
            {'name': 'Chess'},
          ),
        );
        async.flushMicrotasks();
        expect(written, ['clubs/a']);

        answer(server);
        async.flushMicrotasks();

        expect(written, ['clubs/a', 'clubs/a']);
      });
    });
  }
}
