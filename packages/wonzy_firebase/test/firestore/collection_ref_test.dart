// What was written shows in the next read.
// ignore_for_file: unused_result

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

import '../support/club.dart';

void main() {
  late FakeFirebaseFirestore db;
  late WonzyFire fire;
  late SoftDeleteCollectionRef<Club> clubs;
  late CollectionRef<Club> plain;

  setUp(() {
    db = FakeFirebaseFirestore();
    fire = WonzyFire(db);
    clubs = SoftDeleteCollectionRef<Club>(
      fire,
      path: 'clubs',
      fromDoc: Club.fromDoc,
      toMap: (club) => club.toMap(),
    );
    plain = CollectionRef<Club>(
      fire,
      path: 'cities/izmir/clubs',
      fromDoc: Club.fromDoc,
      toMap: (club) => club.toMap(),
    );
  });

  group('a collection with soft delete', () {
    test('saves a model and reads it back', () async {
      final added = await clubs.add(const Club(name: 'Chess', members: 3));
      final id = added.dataOrNull!.id;

      expect(
        (await clubs.get(id)).dataOrNull,
        Club(id: id, name: 'Chess', members: 3),
      );
      final saved = (await db.doc('clubs/$id').get()).data();
      expect(saved, containsPair('isDeleted', false));
      expect(saved?.keys, containsAll(<String>['createdAt', 'updatedAt']));
    });

    test('set creates and replaces', () async {
      await clubs.set('a', const Club(name: 'Chess', tags: ['board']));
      await clubs.set('a', const Club(name: 'Go'));

      expect(
        (await clubs.get('a')).dataOrNull,
        const Club(id: 'a', name: 'Go'),
      );
    });

    test('update changes only the named fields', () async {
      await clubs.set('a', const Club(name: 'Chess', members: 1));

      final result = await clubs.update(
        'a',
        (c) => [c['name'].set('Go'), c['members'].increment(2)],
      );

      expect(result.isSuccess, isTrue);
      expect(
        (await clubs.get('a')).dataOrNull,
        const Club(id: 'a', name: 'Go', members: 3),
      );
    });

    test('a soft deleted document is hidden until it is restored', () async {
      await clubs.set('a', const Club(name: 'Chess'));
      await clubs.set('b', const Club(name: 'Go'));

      await clubs.softDelete('a', actorId: 'user');

      expect(
        await clubs.get('a'),
        const FireSuccess<Club?, FirestoreError>(null),
      );
      expect((await clubs.get('a', includeDeleted: true)).dataOrNull?.id, 'a');
      expect(await _ids(clubs), ['b']);
      expect(await _ids(clubs.includeDeleted()), ['a', 'b']);
      expect(await _ids(clubs.onlyDeleted()), ['a']);
      expect((await clubs.watch('a').first).dataOrNull, isNull);
      expect(
        (await clubs.watch('a', includeDeleted: true).first).dataOrNull?.id,
        'a',
      );

      await clubs.restore('a');

      expect((await clubs.get('a')).dataOrNull?.id, 'a');
      expect(await _ids(clubs), ['a', 'b']);
      expect(await _ids(clubs.onlyDeleted()), isEmpty);
    });

    test('hardDelete removes the document for good', () async {
      await clubs.set('a', const Club(name: 'Chess'));

      await clubs.hardDelete('a');

      expect((await db.doc('clubs/a').get()).exists, isFalse);
    });

    test(
      'nativeQuery hides deleted documents, nativeReference does not',
      () async {
        await clubs.set('a', const Club(name: 'Chess'));
        await clubs.softDelete('a', actorId: 'user');

        expect((await clubs.nativeQuery.get()).docs, isEmpty);
        expect((await clubs.nativeReference.get()).docs, hasLength(1));
      },
    );
  });

  group('a collection without soft delete', () {
    test('has no soft delete and writes no fields for it', () async {
      await plain.set('a', const Club(name: 'Chess'));

      expect(
        () => (plain as dynamic).softDelete('a', actorId: 'user'),
        throwsNoSuchMethodError,
      );
      expect(() => (plain as dynamic).onlyDeleted(), throwsNoSuchMethodError);
      final saved = await db.doc('cities/izmir/clubs/a').get();
      expect(saved.data()!.keys.toSet(), {
        'name',
        'members',
        'tags',
        'createdAt',
        'updatedAt',
      });
      expect((await plain.get('a')).dataOrNull?.name, 'Chess');
      expect((await plain.watch('a').first).dataOrNull?.name, 'Chess');
      expect(await _ids(plain), ['a']);
    });
  });

  group('failures', () {
    test('a document that does not fit the model', () async {
      await db.doc('clubs/a').set({'isDeleted': false});

      final single = await clubs.get('a');
      final list = await clubs.getList();

      for (final error in [single.errorOrNull, list.errorOrNull]) {
        expect(error?.code, FirestoreErrorCode.parse);
        expect(error?.path, 'clubs/a');
      }
    });

    test('a model that cannot be converted', () async {
      final broken = CollectionRef<Club>(
        fire,
        path: 'clubs',
        fromDoc: Club.fromDoc,
        toMap: (_) => throw const FormatException('broken'),
      );

      final added = await broken.add(const Club(name: 'Chess'));
      final saved = await broken.set('a', const Club(name: 'Chess'));

      expect(added.errorOrNull?.cause, isFormatException);
      expect(saved.errorOrNull?.cause, isFormatException);
      expect((await db.collection('clubs').get()).docs, isEmpty);
    });

    test('an update of a document that does not exist', () async {
      final result = await clubs.update('a', (c) => [c['name'].set('Go')]);

      expect(result.errorOrNull?.code, FirestoreErrorCode.notFound);
    });

    final badUpdates = <String, List<FieldChange> Function(DocFields)>{
      'no change': (c) => [],
      'two changes of a field': (c) => [c['name'].set('a'), c['name'].set('b')],
      'a map and a field in it': (c) => [
        c['address'].set({'city': 'Izmir'}),
        c['address.city'].set('Ankara'),
      ],
      'a field and the map around it': (c) => [
        c['address.city'].set('Ankara'),
        c['address'].set({'city': 'Izmir'}),
      ],
      'a meta field': (c) => [c['isDeleted'].set(true)],
      'the id': (c) => [c.documentId.set('b')],
      'an empty name': (c) => [c['address.'].set('b')],
    };
    for (final MapEntry(key: label, value: changes) in badUpdates.entries) {
      test('an update with $label', () async {
        await clubs.set('a', const Club(name: 'Chess'));

        final result = await clubs.update('a', changes);

        expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
        expect((await clubs.get('a')).dataOrNull?.name, 'Chess');
      });
    }

    for (final path in [
      '',
      'clubs/a',
      'clubs//posts',
      '/clubs',
      'a/b/',
      'clubs/../posts',
      'clubs/__a__/posts',
      'clubs/{clubId}/posts',
    ]) {
      test('the path "$path" is an ArgumentError', () {
        expect(
          () => CollectionRef<Club>(
            fire,
            path: path,
            fromDoc: Club.fromDoc,
            toMap: (club) => club.toMap(),
          ),
          throwsArgumentError,
        );
      });
    }

    for (final (label, ids) in <(String, Map<String, String>)>[
      ('leads to another collection', {'clubId': 'a/posts/b'}),
      ('is empty', {'clubId': ''}),
      ('is reserved', {'clubId': '__a__'}),
      ('is not in the path', {'clubId': 'a', 'postId': 'b'}),
    ]) {
      test('an id that $label is an ArgumentError', () {
        expect(
          () => SoftDeleteCollectionRef<Club>(
            fire,
            path: 'clubs/{clubId}/posts',
            ids: ids,
            fromDoc: Club.fromDoc,
            toMap: (club) => club.toMap(),
          ),
          throwsArgumentError,
        );
      });
    }

    test('a setting that cannot work is an ArgumentError', () {
      expect(
        () => WonzyFire(db, config: const FireConfig(pageSize: 0)),
        throwsArgumentError,
      );
      expect(
        () => WonzyFire(
          db,
          config: const FireConfig(metaFields: MetaFields(createdAt: '')),
        ),
        throwsArgumentError,
      );
    });
  });

  test('the ids of the path lead to a collection below a document', () async {
    final posts = CollectionRef<Club>(
      fire,
      path: 'clubs/{clubId}/posts/{postId}/likes',
      ids: const {'clubId': 'a', 'postId': '{x}'},
      fromDoc: Club.fromDoc,
      toMap: (club) => club.toMap(),
    );

    expect(posts.nativeReference.path, 'clubs/a/posts/{x}/likes');
  });

  test('a collection writes only the times that it asks for', () async {
    Map<String, Object?> toMap(Club club) => club.toMap();
    final log = CollectionRef<Club>(
      fire,
      path: 'log',
      fromDoc: Club.fromDoc,
      toMap: toMap,
      times: FireTimes.created,
    );
    final soft = SoftDeleteCollectionRef<Club>(
      fire,
      path: 'soft',
      fromDoc: Club.fromDoc,
      toMap: toMap,
      times: FireTimes.none,
    );

    await log.set('a', const Club(name: 'Chess'));
    await soft.set('a', const Club(name: 'Chess'));

    expect((await db.doc('log/a').get()).data()!.keys, [
      ...const Club(name: '').toMap().keys,
      'createdAt',
    ]);
    expect((await db.doc('soft/a').get()).data()!.keys, [
      ...const Club(name: '').toMap().keys,
      'isDeleted',
      'deletedAt',
      'deletedBy',
    ]);
  });

  test('a soft delete and a restore can change other fields', () async {
    Future<Map<String, Object?>?> saved(String id) async =>
        (await db.doc('clubs/$id').get()).data();
    for (final id in ['a', 'b', 'c']) {
      await clubs.set(id, const Club(name: 'Chess'));
    }

    await clubs.softDelete(
      'a',
      actorId: 'user',
      changes: (f) => [f['reason'].set('spam')],
    );
    await fire.runBatch(
      (batch) => clubs
          .inBatch(batch)
          .softDelete(
            'b',
            actorId: 'user',
            changes: (f) => [f['reason'].set('old')],
          ),
    );
    await fire.runTransaction(
      (tx) async => clubs
          .inTransaction(tx)
          .softDelete(
            'c',
            actorId: 'user',
            changes: (f) => [f['reason'].set('wish')],
          ),
    );
    for (final (id, reason) in [('a', 'spam'), ('b', 'old'), ('c', 'wish')]) {
      expect(await saved(id), containsPair('reason', reason));
      expect(await saved(id), containsPair('deletedBy', 'user'));
    }

    await clubs.restore('a', changes: (f) => [f['reason'].set(null)]);
    await fire.runBatch(
      (batch) => clubs
          .inBatch(batch)
          .restore('b', changes: (f) => [f['reason'].set(null)]),
    );
    for (final id in ['a', 'b']) {
      expect(await saved(id), containsPair('reason', null));
      expect(await saved(id), containsPair('isDeleted', false));
    }
  });

  test('those changes cannot be of a field that is written anyway', () async {
    await clubs.set('a', const Club(name: 'Chess'));
    List<FieldChange> changes(DocFields f) => [f['deletedBy'].set('nobody')];

    final results = [
      await clubs.softDelete('a', actorId: 'user', changes: changes),
      await clubs.restore('a', changes: changes),
      await fire.runBatch(
        (batch) => clubs
            .inBatch(batch)
            .softDelete('a', actorId: 'user', changes: changes),
      ),
      await fire.runBatch(
        (batch) => clubs.inBatch(batch).restore('a', changes: changes),
      ),
    ];

    for (final result in results) {
      final FireResult<Object?, FirestoreError> failure = result;
      expect(failure.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
    }
    expect((await clubs.get('a')).dataOrNull?.name, 'Chess');
  });

  test('a new id leads to a document that does not exist yet', () async {
    final id = clubs.newId();

    expect(id, isNot(clubs.newId()));
    expect((await clubs.get(id)).dataOrNull, isNull);
    await clubs.set(id, const Club(name: 'Chess'));
    expect((await clubs.get(id)).dataOrNull?.name, 'Chess');
  });

  test('a batch and a transaction hand over those of the SDK', () async {
    final batch = await fire.runBatch(
      (batch) =>
          batch.nativeBatch.set(clubs.nativeReference.doc('a'), {'name': 'Go'}),
    );
    final transaction = await fire.runTransaction((tx) async {
      final ref = plain.nativeReference.doc('b');
      tx.nativeTransaction.set(ref, {'name': 'Chess'});
    }, maxAttempts: 1);

    expect(batch.isSuccess, isTrue);
    expect(transaction.isSuccess, isTrue);
    expect((await db.doc('clubs/a').get()).data(), {'name': 'Go'});
    expect((await db.doc('cities/izmir/clubs/b').get()).data(), {
      'name': 'Chess',
    });
  });

  test('a transaction without an attempt is an ArgumentError', () {
    expect(
      () => fire.runTransaction((tx) async {}, maxAttempts: 0),
      throwsArgumentError,
    );
  });

  test('a batch or transaction of another WonzyFire is a StateError', () async {
    final other = WonzyFire(db);

    await expectLater(
      other.runBatch((batch) => clubs.inBatch(batch).hardDelete('a')),
      throwsStateError,
    );
    await expectLater(
      other.runTransaction((tx) => plain.inTransaction(tx).get('a')),
      throwsStateError,
    );
  });

  group('a batch', () {
    test('applies the writes of several collections', () async {
      await clubs.set('deleted', const Club(name: 'a'));
      await clubs.set('restored', const Club(name: 'b'));
      await clubs.softDelete('restored', actorId: 'user');
      await plain.set('removed', const Club(name: 'c'));
      await plain.set('updated', const Club(name: 'd'));
      late String added;

      final result = await fire.runBatch((batch) {
        added = clubs.inBatch(batch).add(const Club(name: 'e'));
        clubs.inBatch(batch)
          ..softDelete('deleted', actorId: 'user')
          ..restore('restored');
        plain.inBatch(batch)
          ..set('set', const Club(name: 'f'))
          ..update('updated', (c) => [c['name'].set('new')])
          ..hardDelete('removed');
      });

      expect(result.dataOrNull?.status, WriteStatus.confirmed);
      expect((await _ids(clubs)).toSet(), {'restored', added});
      expect((await _ids(plain)).toSet(), {'set', 'updated'});
      expect((await plain.get('updated')).dataOrNull?.name, 'new');
    });

    test('sends nothing when one write is wrong', () async {
      final broken = CollectionRef<Club>(
        fire,
        path: 'clubs',
        fromDoc: Club.fromDoc,
        toMap: (_) => throw const FormatException('broken'),
      );

      for (final write in <void Function(FireBatch)>[
        (batch) => clubs.inBatch(batch).update('a', (c) => []),
        (batch) => broken.inBatch(batch).set('b', const Club(name: 'x')),
        (batch) => broken.inBatch(batch).add(const Club(name: 'x')),
      ]) {
        final result = await fire.runBatch((batch) {
          clubs.inBatch(batch).set('a', const Club(name: 'Chess'));
          try {
            write(batch);
          } on Exception {
            // Ignored on purpose.
          }
        });

        expect(result.isSuccess, isFalse);
        expect((await db.collection('clubs').get()).docs, isEmpty);
      }
    });

    test('rejects an async body', () async {
      final result = await fire.runBatch(
        (batch) async => clubs.inBatch(batch).hardDelete('a'),
      );

      expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
    });
  });

  group('a transaction', () {
    test('reads and writes with both kinds of collections', () async {
      await clubs.set('a', const Club(name: 'Chess', members: 1));
      await plain.set('a', const Club(name: 'Go', members: 5));

      final result = await fire.runTransaction((transaction) async {
        final soft = clubs.inTransaction(transaction);
        final hard = plain.inTransaction(transaction);
        final sum =
            (await soft.get('a'))!.members + (await hard.get('a'))!.members;
        soft.update('a', (c) => [c['members'].set(sum)]);
        hard.hardDelete('a');
        return sum;
      });

      expect(result, const FireSuccess<int, FirestoreError>(6));
      expect((await clubs.get('a')).dataOrNull?.members, 6);
      expect((await plain.get('a')).dataOrNull, isNull);
    });

    test('hides a soft deleted document unless it is asked for', () async {
      await clubs.set('a', const Club(name: 'Chess'));
      await clubs.softDelete('a', actorId: 'user');

      final result = await fire.runTransaction((transaction) async {
        final soft = clubs.inTransaction(transaction);
        final found = (
          await soft.get('a'),
          (await soft.get('a', includeDeleted: true))?.id,
        );
        soft.restore('a');
        return found;
      });

      expect(result.dataOrNull, (null, 'a'));
      expect((await clubs.get('a')).dataOrNull?.id, 'a');
    });

    test('hands over the reason of an abort', () async {
      final result = await fire.runTransaction<void>(
        (_) => throw const TransactionAbort('full'),
      );

      expect(result.errorOrNull?.code, FirestoreErrorCode.abortedByCaller);
      expect(result.errorOrNull?.reason, 'full');
    });
  });
}

Future<List<String>> _ids(FireQuery<Club, DocFields> query) async => [
  for (final club in (await query.getList()).dataOrNull!) club.id,
];
