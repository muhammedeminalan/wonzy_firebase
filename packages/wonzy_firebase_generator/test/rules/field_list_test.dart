import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/field_list.dart';

void main() {
  test('a short list is one line', () {
    expect(fieldListFunction('clubs', ['name', 'memberCount']), [
      "function clubsFields() { return ['name', 'memberCount']; }",
    ]);
  });

  test('a list above 80 characters has a line for each name', () {
    final name = 'n' * 36;

    expect(fieldListFunction('clubs', ['a', name]).single, hasLength(80));
    expect(fieldListFunction('clubs', ['a', '${name}n']), [
      'function clubsFields() {',
      '  return [',
      "    'a',",
      "    '${name}n'",
      '  ];',
      '}',
    ]);
  });

  // The emulator test of the rules proves that Firestore reads them like this.
  const literals = {
    'name': "'name'",
    'web.site': "'web.site'",
    "it's": r"'it\'s'",
    'say "hi"': "'say \"hi\"'",
    r'a\b': r"'a\\b'",
    r'$(a)': r"'$(a)'",
    'ülke 😀': "'ülke 😀'",
    'a\nb\x00': r"'a\u000ab\u0000'",
  };
  for (final MapEntry(key: text, value: literal) in literals.entries) {
    test('the literal $literal', () => expect(rulesString(text), literal));
  }
}
