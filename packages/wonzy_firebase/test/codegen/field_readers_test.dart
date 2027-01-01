import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/codegen/field_readers.dart';

import '../support/stub_reference.dart';

enum _Color { red, green }

enum _City {
  ankara('Ankara');

  const _City(this.name);

  /// Hides the name of the value.
  final String name;
}

/// Reads a field with [value].
FireValueReader _field(Object? value) =>
    FireMapReader('Club', {'x': value})['x'];

final FireValueReader _missing = const FireMapReader('Club', {})['x'];

Matcher _fails(String message) => throwsA(
  isA<FormatException>().having((error) => error.message, 'message', message),
);

void main() {
  final time = DateTime.utc(2027);
  const point = GeoPoint(1, 2);
  final blob = Blob(Uint8List(1));
  final reference = StubReference();

  /// For every reader, how messages call its type and a value that it reads.
  final readers = <String, (Object Function(FireValueReader), Object)>{
    'a String': ((value) => value.asString(), 'a'),
    'an int': ((value) => value.asInt(), 1),
    'a double': ((value) => value.asDouble(), 1.5),
    'a num': ((value) => value.asNum(), 1.5),
    'a bool': ((value) => value.asBool(), true),
    'a DateTime': ((value) => value.asDateTime(), time),
    'a GeoPoint': ((value) => value.asGeoPoint(), point),
    'a Blob': ((value) => value.asBlob(), blob),
    'a DocumentReference': ((value) => value.asReference(), reference),
    'a List': ((value) => value.asList((item) => item.asInt()), [1]),
    'a Map': ((value) => value.asMap((item) => item.asInt()), {'a': 1}),
  };

  for (final MapEntry(key: type, value: (read, value)) in readers.entries) {
    group(type, () {
      test('is read', () {
        expect(read(_field(value)), value);
      });

      test('is not null, missing or of another type', () {
        // No reader accepts this one.
        final other = Object();

        expect(
          () => read(_missing),
          _fails('Club.x: expected $type, but the field is missing.'),
        );
        expect(
          () => read(_field(null)),
          _fails('Club.x: expected $type, found null.'),
        );
        expect(
          () => read(_field(other)),
          _fails('Club.x: expected $type, found an unsupported type.'),
        );
      });
    });
  }

  test('a message names the type that was found', () {
    final found = {
      'a String': 'a',
      'an int': 1,
      'a double': 1.5,
      'a DateTime': time,
      'a Timestamp': Timestamp(1, 0),
      'a GeoPoint': point,
      'a Blob': blob,
      'a DocumentReference': reference,
      'a List': [1],
      'a Map': {'a': 1},
    };

    for (final MapEntry(key: type, :value) in found.entries) {
      expect(
        () => _field(value).asBool(),
        _fails('Club.x: expected a bool, found $type.'),
      );
    }
    expect(
      () => _field(true).asString(),
      _fails('Club.x: expected a String, found a bool.'),
    );
  });

  group('numbers', () {
    test('a whole number is a double', () {
      expect(_field(2).asDouble(), isA<double>().having((n) => n, '', 2));
    });

    test('a whole double is an int', () {
      expect(_field(2.0).asInt(), isA<int>().having((n) => n, '', 2));
    });

    test('a double that is not whole is no int', () {
      for (final value in [2.5, double.nan, double.infinity, 1e300]) {
        expect(
          () => _field(value).asInt(),
          _fails('Club.x: expected an int, found a double.'),
        );
      }
    });

    test('a num keeps its type', () {
      expect(_field(2).asNum(), isA<int>());
      expect(_field(2.5).asNum(), isA<double>());
    });
  });

  group('enums', () {
    test('are read by the name of the value', () {
      expect(_field('green').asEnum(_Color.values), _Color.green);
      expect(_field('ankara').asEnum(_City.values), _City.ankara);
    });

    test('are stored by the name of the value', () {
      expect(FireValueReader.nameOf(_Color.green), 'green');
      expect(FireValueReader.nameOf(_City.ankara), 'ankara');
      expect(FireValueReader.nameOf(null), isNull);
    });

    test('fail for an unknown name without repeating it', () {
      expect(
        () => _field('secret').asEnum(_Color.values),
        _fails('Club.x: expected one of red, green, found another text.'),
      );
      expect(
        () => _field('Ankara').asEnum(_City.values),
        _fails('Club.x: expected one of ankara, found another text.'),
      );
    });

    test('fail for something that is no text', () {
      expect(
        () => _field(1).asEnum(_Color.values),
        _fails('Club.x: expected a String, found an int.'),
      );
    });
  });

  group('orNull', () {
    String? read(FireValueReader value) =>
        value.orNull((value) => value.asString());

    test('returns null for null and for a missing field', () {
      expect(read(_field(null)), isNull);
      expect(read(_missing), isNull);
    });

    test('reads a value and still checks its type', () {
      expect(read(_field('a')), 'a');
      expect(
        () => read(_field(1)),
        _fails('Club.x: expected a String, found an int.'),
      );
    });
  });

  group('orDefault', () {
    int read(FireValueReader value) =>
        value.orDefault(7, (value) => value.asInt());

    test('returns the default for a missing field only', () {
      expect(read(_missing), 7);
      expect(read(_field(1)), 1);
      expect(
        () => read(_field(null)),
        _fails('Club.x: expected an int, found null.'),
      );
    });
  });

  group('a message has the place', () {
    test('of an item', () {
      expect(
        () => _field(['a', 'b', 3]).asList((item) => item.asString()),
        _fails('Club.x[2]: expected a String, found an int.'),
      );
      expect(
        () => _field([null]).asSet((item) => item.asString()),
        _fails('Club.x[0]: expected a String, found null.'),
      );
    });

    test('of a value in a map, without its key', () {
      expect(
        () => _field({
          'a': 1,
          'ada@example.org': '',
        }).asMap((value) => value.asInt()),
        _fails('Club.x[*]: expected an int, found a String.'),
      );
    });

    test('of a field in a nested model', () {
      String city(Map<String, Object?> map, [FireValueReader? place]) =>
          FireMapReader('Address', map, place)['city'].asString();
      final value = _field([
        {'city': 'a'},
        <String, Object?>{},
      ]);

      expect(city({'city': 'a'}), 'a');
      expect(
        () => city({}),
        _fails('Address.city: expected a String, but the field is missing.'),
      );
      expect(
        () => value.asList((item) => item.asModel(city)),
        _fails('Club.x[1].city: expected a String, but the field is missing.'),
      );
    });
  });

  test('a set drops repeated items', () {
    expect(_field([1, 2, 1]).asSet((item) => item.asInt()), {1, 2});
  });
}
