import 'package:analyzer/dart/analysis/features.dart';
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
          features: FeatureSet.latestLanguageVersion(),
        ),
        expected,
      );
    });
  }
}
