import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

const Map<String, FieldRules> _rules = {
  'name': FieldRules(isNotEmpty: true, maxLength: 3),
  'level': FieldRules(min: 1, max: 5.5),
  'tags': FieldRules(isNotEmpty: true, maxLength: 2),
  'parent': FieldRules(fields: _self),
  'children': FieldRules(maxLength: 2, items: FieldRules(fields: _self)),
  'byKey': FieldRules(
    maxLength: 1,
    items: FieldRules(items: FieldRules(fields: _self)),
  ),
};

Map<String, FieldRules> _self() => _rules;

void main() {
  const allowed = <Map<String, Object?>>[
    {},
    {'name': null, 'level': null, 'tags': null, 'parent': null, 'byKey': null},
    {'name': 'a', 'level': 1},
    {'name': 'abc', 'level': 5.5},
    {'name': ' '},
    {
      'tags': ['', ''],
    },
    {
      'tags': {'a': 1},
    },
    {'children': <Object?>[], 'byKey': <String, Object?>{}},
    {
      'parent': {
        'name': 'a',
        'parent': {'name': 'b'},
      },
    },
    {
      'children': [
        null,
        {'level': 2},
      ],
    },
    {'other': ''},
  ];
  for (final data in allowed) {
    test('$data is allowed', () {
      expect(FieldRules.checked('Club', _rules, data), same(data));
    });
  }

  const broken = <(Map<String, Object?>, String)>[
    ({'name': ''}, '"Club.name" must not be empty'),
    ({'name': 'secret'}, '"Club.name" must have a length of at most 3'),
    // Two characters for a reader, and four for Dart and for Security Rules.
    ({'name': '😀😀'}, '"Club.name" must have a length of at most 3'),
    ({'level': 0}, '"Club.level" must be at least 1'),
    ({'level': 0.99}, '"Club.level" must be at least 1'),
    ({'level': 6}, '"Club.level" must be at most 5.5'),
    ({'level': double.nan}, '"Club.level" must be at least 1'),
    ({'tags': <Object?>[]}, '"Club.tags" must not be empty'),
    ({'tags': <String, Object?>{}}, '"Club.tags" must not be empty'),
    (
      {
        'tags': ['a', 'b', 'c'],
      },
      '"Club.tags" must have a length of at most 2',
    ),
    (
      {
        'parent': {
          'parent': {'name': ''},
        },
      },
      '"Club.parent.parent.name" must not be empty',
    ),
    (
      {
        'children': [
          {'name': 'a'},
          {'name': ''},
        ],
      },
      '"Club.children[1].name" must not be empty',
    ),
    (
      {
        'byKey': {
          'secret': [
            {'level': 9},
          ],
        },
      },
      '"Club.byKey[*][0].level" must be at most 5.5',
    ),
  ];
  for (final (data, problem) in broken) {
    test('a write fails: $problem', () {
      expect(
        () => FieldRules.checked('Club', _rules, data),
        throwsA(
          isA<FirestoreError>()
              .having((e) => e.code, 'code', FirestoreErrorCode.invalidArgument)
              .having((e) => e.message, 'message', 'The field $problem.'),
        ),
      );
    });
  }

  test('a limit of NaN from above is broken too', () {
    expect(
      const FieldRules(max: 1).problemOf(double.nan, 'x'),
      'The field "x" must be at most 1.',
    );
  });
}
