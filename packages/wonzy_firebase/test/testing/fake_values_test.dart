import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart' show Json;
import 'package:wonzy_firebase/src/testing/fake_values.dart';
import 'package:wonzy_firebase/testing.dart';

void main() {
  final time = Timestamp(100, 0);

  test('values of every type are sorted as Firestore documents it', () {
    final db = FakeFirestore();
    final sorted = <Object?>[
      null,
      false,
      true,
      double.nan,
      double.negativeInfinity,
      -1,
      0.5,
      1,
      Timestamp(1, 0),
      Timestamp(1, 1),
      PendingTime(Timestamp(0, 0)),
      PendingTime(Timestamp(0, 1)),
      '',
      'a',
      'aa',
      'b',
      '\uffff',
      // Its first UTF-16 unit is smaller than \uffff, but its code point is
      // not.
      '🎉',
      Blob(Uint8List.fromList([1])),
      Blob(Uint8List.fromList([1, 0])),
      db.doc('a/b'),
      db.doc('a/b/a/a'),
      db.doc('a/c'),
      const GeoPoint(1, 2),
      const GeoPoint(1, 3),
      const GeoPoint(2, 0),
      const <Object?>[],
      const [1],
      const [1, 1],
      const [2],
      const VectorValue([1]),
      const VectorValue([2]),
      const <String, Object?>{},
      const {'a': 1},
      const {'b': 0, 'a': 2},
      const {'b': 0},
    ];

    for (var i = 0; i < sorted.length; i++) {
      for (var j = 0; j < sorted.length; j++) {
        expect(
          compareValues(sorted[i], sorted[j]).sign,
          i.compareTo(j),
          reason: '${sorted[i]} and ${sorted[j]}',
        );
      }
    }
  });

  test('a list can have maps with lists', () {
    const value = [
      {
        'a': [1],
      },
    ];
    expect(encodeValue(value, time: time), value);
  });

  test('deleting below something that is no map changes nothing', () {
    Json delete(Json fields) =>
        writePath(fields, ['a', 'b', 'c'], (_) => deletedField);
    expect(delete({'n': 1}), {'n': 1});
    expect(delete({'a': 1}), {'a': 1});
    expect(
      delete({
        'a': {
          'b': {'c': 1},
        },
      }),
      {
        'a': {'b': <String, Object?>{}},
      },
    );
  });

  test('a vector with fewer numbers comes first', () {
    const short = VectorValue([9]);
    const long = VectorValue([1, 2]);
    expect(compareValues(short, long), isNegative);
  });

  test('a whole number equals the same double, as in Firestore', () {
    expect(isSame(1, 1.0), isTrue);
    expect(isSame(1, 1.5), isFalse);
  });

  test('a stored value is a copy, with the types of Firestore', () {
    final list = [DateTime.utc(2027)];
    final stored = encodeFields({
      'list': list,
      'map': {'a': true},
    }, time: time);
    list.clear();

    expect(stored, {
      'list': [Timestamp.fromDate(DateTime.utc(2027))],
      'map': {'a': true},
    });
  });

  test('what Firestore cannot store is an ArgumentError', () {
    for (final value in [
      Object(),
      [
        [1],
      ],
      [FieldValue.serverTimestamp()],
      [
        {'at': FieldValue.serverTimestamp()},
      ],
      FieldValue.arrayUnion([
        [1],
      ]),
      FieldValue.arrayUnion([FieldValue.serverTimestamp()]),
      {1: 'a number as the key'},
      FieldValue.delete(),
      {'deep': #symbol},
    ]) {
      expect(
        () => encodeValue(value, time: time),
        throwsArgumentError,
        reason: '$value',
      );
    }
  });

  test('field values change what was there', () {
    Object? change(FieldValue value, Object? before) =>
        applyFieldValue(value, before, time: time);

    expect(change(FieldValue.serverTimestamp(), 1), time);
    expect(change(FieldValue.delete(), 1), deletedField);
    expect(change(FieldValue.increment(2), 1), 3);
    expect(change(FieldValue.increment(0.5), 1), 1.5);
    expect(change(FieldValue.increment(2), 'text'), 2);
    expect(change(FieldValue.increment(2), null), 2);
    expect(change(FieldValue.arrayUnion([2, 3, 3]), [1, 2]), [1, 2, 3]);
    expect(change(FieldValue.arrayUnion([1]), 'text'), [1]);
    expect(change(FieldValue.arrayRemove([1, 5]), [1, 2, 1]), [2]);
  });

  test('a path changes one field and keeps its neighbours', () {
    const fields = {
      'a': {'b': 1, 'c': 2},
      'd': 3,
    };

    expect(writePath(fields, ['a', 'b'], (before) => [before]), {
      'a': {
        'b': [1],
        'c': 2,
      },
      'd': 3,
    });
    expect(writePath(fields, ['d', 'e'], (before) => before), {
      'a': {'b': 1, 'c': 2},
      'd': {'e': null},
    });
    expect(writePath(fields, ['a', 'b'], (_) => deletedField), {
      'a': {'c': 2},
      'd': 3,
    });
    expect(readPath(fields, ['a', 'c']), (exists: true, value: 2));
    expect(readPath(fields, ['d', 'e']), (exists: false, value: null));
  });
}
