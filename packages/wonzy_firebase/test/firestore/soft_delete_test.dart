import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/deleted_filter.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';
import 'package:wonzy_firebase/src/firestore/firestore_writer.dart';
import 'package:wonzy_firebase/src/firestore/meta_fields.dart'
    show MetaPayloads;
import 'package:wonzy_firebase/src/firestore/write_payloads.dart';

import '../support/firestore_stubs.dart'
    show ReadModel, StubCollection, StubDocument;

void main() {
  const guard = FirestoreGuard(FireConfig());
  final reader = FirestoreReader(guard);
  // Renamed on purpose: nothing may depend on the default names.
  final payloads = WritePayloads(
    MetaPayloads(
      const MetaFields(
        isDeleted: 'deleted',
        deletedAt: 'deleted_at',
        deletedBy: 'deleted_by',
      ),
    ),
    softDelete: true,
  );
  const exclude = DeletedFilter('deleted', DeletedDocuments.exclude);
  const include = DeletedFilter('deleted', DeletedDocuments.include);
  const only = DeletedFilter('deleted', DeletedDocuments.only);

  late FakeFirebaseFirestore db;
  late CollectionReference<Map<String, Object?>> clubs;
  late List<String> written;
  late FirestoreWriter writer;

  Future<Map<String, Object?>?> saved(String id) async =>
      (await clubs.doc(id).get()).data();

  setUp(() async {
    db = FakeFirebaseFirestore();
    clubs = db.collection('clubs');
    written = [];
    writer = FirestoreWriter(guard, written.add);
    for (final id in ['a', 'b']) {
      await writer.set(clubs, id, payloads, {'name': id});
    }
    written.clear();
  });

  group('after a soft delete', () {
    setUp(() => writer.softDelete(clubs, 'a', payloads, actorId: 'u1'));

    test('the document has who and when, and keeps its fields', () async {
      final fields = await saved('a');

      expect(fields, containsPair('name', 'a'));
      expect(fields, containsPair('deleted', true));
      expect(fields, containsPair('deleted_by', 'u1'));
      expect(fields?['deleted_at'], isA<Timestamp>());
      expect(written, ['clubs/a', 'clubs/a']);
    });

    for (final (filter, ids) in [
      (exclude, ['b']),
      (include, ['a', 'b']),
      (only, ['a']),
    ]) {
      test('a query that says ${filter.documents.name} returns $ids', () async {
        final result = await reader.getList(
          filter.apply(clubs),
          (d) => d.id,
          path: 'clubs',
        );

        expect(result.dataOrNull, ids);
      });
    }

    for (final (filter, a, b) in [
      (exclude, null, 'b'),
      (include, 'a', 'b'),
      (only, 'a', null),
    ]) {
      test('a single read that says ${filter.documents.name}', () async {
        Future<FirestoreResult<String?>> read(String id) =>
            reader.getDocument(clubs, id, (d) => d.id, filter: filter);

        expect(await read('a'), FireSuccess<String?, FirestoreError>(a));
        expect(await read('b'), FireSuccess<String?, FirestoreError>(b));
      });
    }

    test('restore brings it back and keeps the keys as null', () async {
      final result = await writer.restore(clubs, 'a', payloads);

      expect(result.isSuccess, isTrue);
      final fields = await saved('a');
      expect(fields, containsPair('deleted', false));
      expect(fields, containsPair('deleted_at', null));
      expect(fields, containsPair('deleted_by', null));
      expect(
        (await reader.getList(
          exclude.apply(clubs),
          (d) => d.id,
          path: 'clubs',
        )).dataOrNull,
        ['a', 'b'],
      );
    });
  });

  test('a deleted document is not parsed when it is excluded', () async {
    await writer.softDelete(clubs, 'a', payloads, actorId: 'u1');

    final result = await reader.getDocument<String>(
      clubs,
      'a',
      (_) => fail('must not be parsed'),
      filter: exclude,
    );

    expect(result, const FireSuccess<String?, FirestoreError>(null));
  });

  test('a document without the meta field counts as not deleted', () async {
    await clubs.doc('old').set({'name': 'old'});

    final result = await reader.getDocument(
      clubs,
      'old',
      (d) => d.id,
      filter: exclude,
    );

    expect(result.dataOrNull, 'old');
  });

  for (final actorId in ['', '  ']) {
    test('softDelete by "$actorId" is invalid and sends nothing', () async {
      final result = await writer.softDelete(
        StubCollection(
          StubDocument(onWrite: (_) => fail('the SDK must not be called')),
        ),
        'a',
        payloads,
        actorId: actorId,
      );

      expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
      expect(result.errorOrNull?.message, contains('actorId'));
    });
  }

  test('softDelete and restore of a missing document are notFound', () async {
    final deleted = await writer.softDelete(
      clubs,
      'missing',
      payloads,
      actorId: 'u1',
    );
    final restored = await writer.restore(clubs, 'missing', payloads);

    expect(deleted.errorOrNull?.code, FirestoreErrorCode.notFound);
    expect(restored.errorOrNull?.code, FirestoreErrorCode.notFound);
  });

  test('hardDelete removes the document for good', () async {
    final result = await writer.hardDelete(clubs, 'a');

    expect(result.dataOrNull?.status, WriteStatus.confirmed);
    expect(await saved('a'), isNull);
    expect(await saved('b'), isNotNull);
    expect(written, ['clubs/a', 'clubs/a']);
  });
}
