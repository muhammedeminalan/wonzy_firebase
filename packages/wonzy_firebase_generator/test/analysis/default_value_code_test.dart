import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/analysis/default_value_code.dart';

void main() {
  // `low` and `empty` are static members of the class `Level`.
  const codes = {
    '1': '1',
    'low': 'Level.low',
    'low + other': 'Level.low + other',
    'other.low': 'other.low',
    'low.length': 'Level.low.length',
    'Level.low': 'Level.low',
    '.low': '.low',
    "'low'": "'low'",
    r"'$low low'": r"'${Level.low} low'",
    r"'${low} low'": r"'${Level.low} low'",
    'const []': 'const []',
    'const [low, empty]': 'const [Level.low, Level.empty]',
    'const {low: empty}': 'const {Level.low: Level.empty}',
    'const Box(low: low)': 'const Box(low: Level.low)',
    'const Box(1, low: 2)': 'const Box(1, low: 2)',
    'const Box({low: 1})': 'const Box({Level.low: 1})',
    'other ? low : empty': 'other ? Level.low : Level.empty',
    'const Box(other ? low : empty)':
        'const Box(other ? Level.low : Level.empty)',
  };
  for (final MapEntry(key: code, value: expected) in codes.entries) {
    test('$code becomes $expected', () {
      expect(
        defaultValueCode(
          code,
          className: 'Level',
          staticNames: const {'low', 'empty'},
        ),
        expected,
      );
    });
  }

  group('outside of an annotation', () {
    const codes = {
      '1': '1',
      "'a(b)'": "'a(b)'",
      'Level.low': 'Level.low',
      '[]': 'const []',
      '<int>[1, 2]': 'const <int>[1, 2]',
      '{}': 'const {}',
      "{'a': [1]}": "const {'a': [1]}",
      "Address('x', zip: Zip(1))": "const Address('x', zip: Zip(1))",
      'p.Address.empty()': 'const p.Address.empty()',
      'Box<int>([1])': 'const Box<int>([1])',
      'const []': 'const []',
      'const Box([1])': 'const Box([1])',
      'other ? [] : Box([1])': 'other ? const [] : const Box([1])',
      'other ?? [1]': 'other ?? const [1]',
      '(other ? [] : [1])': '(other ? const [] : const [1])',
      '(1 + 2) * 3': '(1 + 2) * 3',
      r"'${other}'": r"'${other}'",
    };
    for (final MapEntry(key: code, value: expected) in codes.entries) {
      test('$code becomes $expected', () {
        expect(constantCode(code), expected);
      });
    }
  });
}
