import 'package:cloud_firestore/cloud_firestore.dart'
    show FieldValue, GetOptions, SetOptions, Source;

import 'support.dart';

void testValues(FirebaseFirestore Function() db) {
  test('every type comes back as it was written', () async {
    final things = newCollection(newFire(db()));
    final time = DateTime.utc(2027, 1, 2, 3, 4, 5, 678, 901);
    final fields = {
      'null': null,
      'bool': true,
      'int': 9007199254740991,
      'double': 1.5,
      'text': 'çğıöşü 🎉',
      'time': time,
      'list': [
        1,
        'a',
        time,
        {'deep': time},
      ],
      'map': {'a': 1, 'time': time},
      'place': const GeoPoint(41, 29),
      'with.dot': 1,
    };

    (await things.set('a', fields)).okay;
    final saved = (await things.get('a', policy: ReadPolicy.serverOnly)).okay!;

    for (final MapEntry(:key, :value) in fields.entries) {
      expect(saved[key], value, reason: key);
    }
    expect((saved['time']! as DateTime).isUtc, isTrue);
    expect(saved['createdAt'], saved['updatedAt']);
    expect(
      (saved['createdAt']! as DateTime).difference(DateTime.now()).abs(),
      lessThan(const Duration(minutes: 1)),
    );
  });

  test('a write of the SDK that merges', () async {
    final fire = newFire(db());
    final ref = newCollection(fire).nativeReference.doc('a');
    Future<Map<String, Object?>?> merge(Map<String, Object?> fields) async {
      (await fire.runBatch(
        (batch) => batch.nativeBatch.set(ref, fields, SetOptions(merge: true)),
      )).okay;
      return (await ref.get(const GetOptions(source: Source.server))).data();
    }

    // It creates the document, and a dot is a part of the name.
    expect(
      await merge({
        'n': FieldValue.increment(1),
        'map': {'a': 1, 'b': 1},
        'old': {'a': 1},
        'gone': 1,
        'a.b': 1,
      }),
      {
        'n': 1,
        'map': {'a': 1, 'b': 1},
        'old': {'a': 1},
        'gone': 1,
        'a.b': 1,
      },
    );
    expect(
      await merge({
        'n': FieldValue.increment(1),
        'map': {
          'a': FieldValue.delete(),
          'c': {'d': 1},
        },
        'old': <String, Object?>{},
        'gone': FieldValue.delete(),
        'list': [1],
      }),
      {
        'n': 2,
        'map': {
          'b': 1,
          'c': {'d': 1},
        },
        'old': <String, Object?>{},
        'a.b': 1,
        'list': [1],
      },
    );
  });

  test('every kind of change', () async {
    final things = newCollection(newFire(db()));
    (await things.set('a', {
      'n': 1,
      'list': [1, 2],
      'gone': 1,
      'map': {'a': 1, 'b': 1},
      'a.b': 1,
    })).okay;
    final before = (await things.get('a')).okay!;

    (await things.update(
      'a',
      (f) => [
        f['n'].increment(2.5),
        f['list'].arrayUnion([2, 3]),
        f['gone'].delete(),
        f['map.a'].set(2),
        f['at'].serverTimestamp(),
        const FieldRef<int>(['a.b']).set(2),
      ],
    )).okay;
    final after = (await things.get('a')).okay!;

    expect(after['n'], 3.5);
    expect(after['list'], [1, 2, 3]);
    expect(after, isNot(contains('gone')));
    expect(after['map'], {'a': 2, 'b': 1});
    expect(after['a.b'], 2);
    expect(after['at'], after['updatedAt']);
    expect(after['createdAt'], before['createdAt']);
    expect(
      (after['updatedAt']! as DateTime).isAfter(
        before['updatedAt']! as DateTime,
      ),
      isTrue,
    );

    (await things.update(
      'a',
      (f) => [
        f['list'].arrayRemove([1, 3]),
      ],
    )).okay;
    expect((await things.get('a')).okay!['list'], [2]);
  });

  test('a document that does not exist', () async {
    final things = newCollection(newFire(db()));

    expect((await things.get('a')).okay, isNull);
    for (final result in [
      await things.update('a', (f) => [f['n'].set(1)]),
      await things.softDelete('a', actorId: 'user'),
      await things.restore('a'),
    ]) {
      expect(result.errorOrNull?.code, FirestoreErrorCode.notFound);
    }
    expect((await things.hardDelete('a')).isSuccess, isTrue);
  });
}
