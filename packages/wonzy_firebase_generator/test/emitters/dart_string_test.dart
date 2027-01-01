import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/emitters/dart_string.dart';

void main() {
  const literals = {
    'name': "'name'",
    '': "''",
    "owner's": '"owner\'s"',
    'say "hi"': "'say \"hi\"'",
    r'a$b': r"r'a$b'",
    r'a\b': r"r'a\b'",
    r"$owner's": r'''r"$owner's"''',
    '\'"\$\\': r"'\u{27}\u{22}\u{24}\u{5c}'",
    'a\nb': r"'a\u{a}b'",
  };
  for (final MapEntry(key: text, value: literal) in literals.entries) {
    test('the literal $literal', () {
      expect(dartString(text), literal);
    });
  }
}
