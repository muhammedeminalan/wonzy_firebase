import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';

import '../support/firestore_stubs.dart'
    show StubDocumentSnapshot, StubSnapshot;

void main() {
  final utc = DateTime.utc(2027, 1, 1, 12, 30, 15, 123, 456);
  final stored = Timestamp.fromDate(utc);

  test('has the id, the path and the fields of the snapshot', () {
    final doc = docFrom(StubSnapshot({'name': 'Chess'}));

    expect(doc?.id, 'a');
    expect(doc?.path, 'clubs/a');
    expect(doc?.data, {'name': 'Chess'});
    expect('$doc', 'FireDoc(clubs/a)');
  });

  test('a snapshot without a document gives null', () {
    expect(docFrom(StubDocumentSnapshot(null)), isNull);
  });

  test('a time becomes a DateTime in UTC with microseconds', () {
    final time = decodeFields({'at': stored})['at'];

    expect(time, utc);
    expect((time as DateTime?)?.isUtc, isTrue);
  });

  test('times inside lists and maps are converted too', () {
    final fields = decodeFields({
      'list': [
        stored,
        {'at': stored},
      ],
      'map': {
        'at': stored,
        'deep': {
          'list': [stored],
        },
      },
    });

    expect(fields, {
      'list': [
        utc,
        {'at': utc},
      ],
      'map': {
        'at': utc,
        'deep': {
          'list': [utc],
        },
      },
    });
  });

  test('maps inside fields are typed by string keys', () {
    // Some platforms return Map<Object?, Object?>.
    final fields = decodeFields({
      'map': <Object?, Object?>{'a': 1},
    });

    expect(fields['map'], isA<Map<String, Object?>>());
  });

  test('every other value stays as it is', () {
    const point = GeoPoint(41, 29);
    final fields = <String, Object?>{
      'null': null,
      'int': 1,
      'double': 1.5,
      'bool': true,
      'text': 'a',
      'point': point,
    };

    expect(decodeFields(fields), fields);
  });
}
