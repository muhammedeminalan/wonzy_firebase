import 'dart:convert';

import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_source.dart';

Matcher _throwsMessage(String message) => throwsA(
  isA<FormatException>().having((error) => error.message, 'message', message),
);

void main() {
  const mistakes = {
    'a block without an end': (
      'a\n// wonzy:begin clubs\nb',
      'Line 2: the block `clubs` has no end. Add `// wonzy:end clubs` after '
          'it.',
    ),
    'a block without a begin': (
      'a\n\n  // wonzy:end clubs',
      'Line 3: the block `clubs` ends, but it has no begin.',
    ),
    'a block in a block': (
      '// wonzy:begin clubs\n// wonzy:begin posts\n'
          '// wonzy:end posts\n// wonzy:end clubs',
      'Line 2: the block `clubs` of line 1 has no end before this marker of '
          '`posts`.',
    ),
    'an end with another name': (
      '// wonzy:begin clubs\n// wonzy:end club',
      'Line 2: the block `clubs` of line 1 has no end before this marker of '
          '`club`.',
    ),
    'the same block twice': (
      '// wonzy:begin clubs\n// wonzy:end clubs\n'
          '// wonzy:begin clubs\n// wonzy:end clubs',
      'Line 3: the block `clubs` exists in line 1 already. Keep one, in a '
          'place where all your rules can call its function.',
    ),
    'a marker behind code': (
      '{ // wonzy:begin clubs\n// wonzy:end clubs',
      'Line 1: a marker needs a line of its own.',
    ),
    'a marker without a name': (
      '// wonzy:begin\n// wonzy:end',
      'Line 1: a marker needs the name of one collection, such as '
          '`// wonzy:begin clubs`.',
    ),
    'a marker with two names': (
      '// wonzy:begin clubs and posts\n// wonzy:end clubs and posts',
      'Line 1: a marker needs the name of one collection, such as '
          '`// wonzy:begin clubs`.',
    ),
  };
  for (final MapEntry(key: name, value: (text, message)) in mistakes.entries) {
    test('$name is an error', () {
      expect(
        () => RulesSource.parse(utf8.encode(text)),
        _throwsMessage(message),
      );
    });
  }

  group('what looks like a marker, but is none, is not ignored:', () {
    for (final (text, line) in const [
      ('/// wonzy:begin clubs', 1),
      ('a\n// größe: wonzy:begin clubs', 2),
      ('/* wonzy:begin clubs */', 1),
      ('/*\n * a\n// wonzy:begin clubs\n// wonzy:end clubs\n*/', 3),
      ('// wonzy:begin clubs\n/* a\n// wonzy:end clubs\n*/', 3),
      ('// // wonzy:begin clubs', 1),
      ('// wonzy: begin clubs', 1),
      ('// wonzy :end clubs', 1),
      ('// wonzy begin clubs', 1),
      ('// wonzy-begin clubs', 1),
      ('// Wonzy:Begin clubs', 1),
      ('// wonzy:start clubs', 1),
      ('// wonzy:beginn clubs', 1),
      ('// wonzy:bgin clubs', 1),
      ('\n# wonzy:begin clubs', 2),
      ('wonzy:begin clubs', 1),
    ]) {
      test(text, () {
        expect(
          () => RulesSource.parse(utf8.encode(text)),
          _throwsMessage(
            'Line $line: this looks like a marker, but is none: '
            '`${text.split('\n')[line - 1]}`. A marker is exactly '
            '`// wonzy:begin clubs` or `// wonzy:end clubs`, on a line of its '
            'own and not in another comment.',
          ),
        );
      });
    }
  });

  group('text of the user in a block is never deleted:', () {
    const own = "function clubsFields() { return ['name']; }";
    for (final text in const [
      'function isOwner() { return true; }',
      '$own\nfunction isOwner() { return true; }',
      '// Ask Ada before you change this.\n$own',
      "function clubsFields() {\n  return ['name', // Ada\n  'city'];\n}",
      "function clubsFields() { return ['name'].concat(['rank']); }",
      'match /clubs/{club} { allow read; }',
      '/* a comment */',
      "function adminFields() { return ['role']; }",
      "function clubFields() { return ['name']; }",
      "function xclubsFields() { return ['name']; }",
      "function clubsFields() { return ['name'",
    ]) {
      test(text, () {
        expect(
          () => RulesSource.parse(
            utf8.encode('// wonzy:begin clubs\n$text\n// wonzy:end clubs'),
          ),
          _throwsMessage(
            'Line 1: the block `clubs` contains something other than '
            '`clubsFields()` with a list of names. Move it out of the block: '
            'everything in there is replaced.',
          ),
        );
      });
    }
  });

  test('a long block that does not fit is rejected at once', () {
    final names = [for (var i = 0; i < 200; i++) "'field$i'"].join('   \n   ');
    expect(
      () => RulesSource.parse(
        utf8.encode(
          '// wonzy:begin clubs\nfunction clubsFields() { return [$names + ]; }'
          '\n// wonzy:end clubs',
        ),
      ),
      throwsFormatException,
    );
  });
}
