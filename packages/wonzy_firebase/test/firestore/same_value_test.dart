import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/firestore/same_value.dart';

void main() {
  Map<String, Object?> fields() => {
    'null': null,
    'text': 'a',
    'time': Timestamp(1, 2),
    'point': const GeoPoint(1, 2),
    'list': [
      1,
      {'a': 1},
    ],
    'map': {
      'deep': {
        'list': [1, 2],
      },
    },
  };

  test('equal contents are the same', () {
    expect(sameValue(fields(), fields()), isTrue);
    expect(sameValue(null, null), isTrue);
    expect(sameValue([double.nan], [double.nan]), isTrue);
    expect(sameValue(double.nan, 1.0), isFalse);
  });

  for (final (label, change) in <(String, void Function(Map<String, Object?>))>[
    ('a value', (map) => map['text'] = 'b'),
    ('a missing key', (map) => map.remove('null')),
    (
      'another key',
      (map) => map
        ..remove('null')
        ..['other'] = null,
    ),
    ('an item', (map) => map['list'] = [1, 2]),
    (
      'the order of a list',
      (map) => map['list'] = (map['list']! as List).reversed.toList(),
    ),
    ('a shorter list', (map) => map['list'] = [1]),
    (
      'a value deep inside',
      (map) => map['map'] = {
        'deep': {
          'list': [1, 3],
        },
      },
    ),
    ('another type', (map) => map['map'] = [1]),
  ]) {
    test('$label makes a difference in both directions', () {
      final changed = fields();
      change(changed);

      expect(sameValue(fields(), changed), isFalse);
      expect(sameValue(changed, fields()), isFalse);
    });
  }
}
