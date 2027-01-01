import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/stub_reference.dart';
import 'models/everything.dart';
import 'models/place.dart';

final _time = DateTime.utc(2027, 1, 2, 3, 4, 5, 6, 7);
final _bytes = Blob(Uint8List.fromList([1, 2]));
final _reference = StubReference();

final _everything = Everything(
  text: 'a',
  count: 1,
  ratio: 1.5,
  amount: 2,
  isOpen: true,
  time: _time,
  point: const GeoPoint(1, 2),
  bytes: _bytes,
  reference: _reference,
  color: Color.green,
  city: City.izmir,
  place: const Place(city: 'x', zone: Zone.south),
  texts: ['a', 'b'],
  numbers: {1, 2},
  scores: {'a': 1.5},
  colors: [Color.red, Color.red],
  cities: {City.ankara},
  palette: {'a': Color.red},
  places: [const Place(city: 'y')],
  deep: {
    'a': [
      null,
      {
        'b': {_time, null},
      },
    ],
  },
);

/// What Firestore stores for [_everything].
final Map<String, Object?> _stored = {
  'text': 'a',
  'count': 1,
  'ratio': 1.5,
  'amount': 2,
  'isOpen': true,
  'time': _time,
  'point': const GeoPoint(1, 2),
  'bytes': _bytes,
  'reference': _reference,
  'color': 'green',
  'city': 'izmir',
  'place': {'city': 'x', 'zone': 'south'},
  'texts': ['a', 'b'],
  'numbers': [1, 2],
  'scores': {'a': 1.5},
  'colors': ['red', 'red'],
  'cities': ['ankara'],
  'palette': {'a': 'red'},
  'places': [
    {'city': 'y', 'zone': 'north'},
  ],
  'deep': {
    'a': [
      null,
      {
        'b': [_time, null],
      },
    ],
  },
};

Matcher _fails(String message) => throwsA(
  isA<FormatException>().having((error) => error.message, 'message', message),
);

void main() {
  test('every type is stored as Firestore needs it', () {
    expect(_everything.toFireMap(), _stored);
  });

  test('every type is read as the model declares it', () {
    final read = EverythingFireModel.fromFireMap(_stored);

    expect(read.text, 'a');
    expect(read.count, 1);
    expect(read.ratio, 1.5);
    expect(read.amount, 2);
    expect(read.isOpen, isTrue);
    expect(read.time, _time);
    expect(read.point, const GeoPoint(1, 2));
    expect(read.bytes, _bytes);
    expect(read.reference, same(_reference));
    expect(read.color, Color.green);
    expect(read.city, City.izmir);
    expect((read.place.city, read.place.zone), ('x', Zone.south));
    expect(read.texts, ['a', 'b']);
    expect(read.numbers, {1, 2});
    expect(read.scores, {'a': 1.5});
    expect(read.colors, [Color.red, Color.red]);
    expect(read.cities, {City.ankara});
    expect(read.palette, {'a': Color.red});
    expect(read.places.single.city, 'y');
    expect(read.deep, _everything.deep);
    expect(read.toFireMap(), _stored);
  });

  for (final field in _stored.keys) {
    test('$field is required', () {
      for (final map in [
        {..._stored}..remove(field),
        {..._stored, field: null},
        {..._stored, field: Object()},
      ]) {
        expect(
          () => EverythingFireModel.fromFireMap(map),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              startsWith('Everything.$field: expected '),
            ),
          ),
        );
      }
    });
  }

  group('the nullable form of every type', () {
    final empty = {
      for (final field in _stored.keys)
        if (field != 'deep') field: null,
    };

    test('is stored as null and read from it', () {
      expect(const Nothing().toFireMap(), empty);
      expect(NothingFireModel.fromFireMap(empty).toFireMap(), empty);
    });

    test('is null for a missing field', () {
      expect(NothingFireModel.fromFireMap({}).toFireMap(), empty);
    });

    test('keeps a value', () {
      final full = {..._stored}..remove('deep');

      expect(NothingFireModel.fromFireMap(full).toFireMap(), full);
    });

    test('keeps null inside of lists and maps', () {
      final items = {
        ...empty,
        'texts': ['a', null],
        'numbers': [1, null],
        'scores': {'a': 1.5, 'b': null},
        'colors': ['red', null],
        'cities': [null, 'ankara'],
        'palette': {'a': null, 'b': 'green'},
        'places': [
          null,
          {'city': 'y', 'zone': 'north'},
        ],
      };

      expect(NothingFireModel.fromFireMap(items).toFireMap(), items);
    });

    test('still checks the type', () {
      expect(
        () => NothingFireModel.fromFireMap({'count': 'a'}),
        _fails('Nothing.count: expected an int, found a String.'),
      );
    });
  });

  group('a field with a default value', () {
    test('uses it in documents that are older than the field', () {
      final read = OdditiesFireModel.fromFireMap({});

      expect((read.level, read.limit), (1, 3));
      expect(read.tags, ['new']);
      expect(PlaceFireModel.fromFireMap({'city': 'x'}).zone, Zone.north);
    });

    test('uses what is stored', () {
      final read = OdditiesFireModel.fromFireMap({
        'level': 5,
        "the owner's": <Object?>[],
        'limit': null,
      });

      expect((read.level, read.limit), (5, null));
      expect(read.tags, isEmpty);
    });

    test('does not hide a stored null', () {
      expect(
        () => OdditiesFireModel.fromFireMap({'level': null}),
        _fails('Oddities.level: expected an int, found null.'),
      );
    });
  });

  test('fields keep their stored name and ignored ones are left out', () {
    expect(const Oddities(null, 5, 9).toFireMap(), {
      r'price.in-$': 5,
      'level': 1,
      "the owner's": ['new'],
      'limit': 3,
    });
  });

  test('a message starts at the outer model', () {
    expect(
      () => EverythingFireModel.fromFireMap({
        ..._stored,
        'places': [
          {'city': 'x', 'zone': 'west'},
        ],
      }),
      _fails(
        'Everything.places[0].zone: expected one of north, south, found '
        'another text.',
      ),
    );
    expect(
      () => PlaceFireModel.fromFireMap({'city': 1}),
      _fails('Place.city: expected a String, found an int.'),
    );
  });
}
