import 'dart:convert';

import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_source.dart';

const _function = ["function clubsFields() { return ['name']; }"];

/// Writes [_function] into every block of [source].
String _rewrite(String source) =>
    latin1.decode(_rewriteBytes(latin1.encode(source)));

List<int> _rewriteBytes(List<int> bytes) {
  final source = RulesSource.parse(bytes);
  return source.replace({for (final block in source.blocks) block: _function});
}

void main() {
  test('only the lines between the markers change', () {
    expect(
      _rewrite('''
rules_version = '2';
service cloud.firestore {
  // wonzy:begin clubs
  function clubsFields() { return ['old']; }
  // wonzy:end clubs
  match /clubs/{club} { allow read; }
}
'''),
      '''
rules_version = '2';
service cloud.firestore {
  // wonzy:begin clubs
  function clubsFields() { return ['name']; }
  // wonzy:end clubs
  match /clubs/{club} { allow read; }
}
''',
    );
  });

  const unusual = {
    'no line break at the end': (
      '// wonzy:begin clubs\n// wonzy:end clubs',
      "// wonzy:begin clubs\nfunction clubsFields() { return ['name']; }\n"
          '// wonzy:end clubs',
    ),
    'line breaks of Windows': (
      'a\r\n// wonzy:begin clubs\r\n// wonzy:end clubs\r\nb\r\n',
      'a\r\n// wonzy:begin clubs\r\n'
          "function clubsFields() { return ['name']; }\r\n"
          '// wonzy:end clubs\r\nb\r\n',
    ),
    'different line breaks': (
      'a\r\nb\n// wonzy:begin clubs\n\r\n\n// wonzy:end clubs\r\n\rc',
      'a\r\nb\n// wonzy:begin clubs\n'
          "function clubsFields() { return ['name']; }\n"
          '// wonzy:end clubs\r\n\rc',
    ),
    'indentation, which the function gets too': (
      '\t  // wonzy:begin clubs  \n // wonzy:end clubs\t\n',
      '\t  // wonzy:begin clubs  \n'
          "\t  function clubsFields() { return ['name']; }\n"
          ' // wonzy:end clubs\t\n',
    ),
    'other spaces in the markers': (
      '//wonzy:begin clubs\n//   wonzy:end   clubs\n',
      "//wonzy:begin clubs\nfunction clubsFields() { return ['name']; }\n"
          '//   wonzy:end   clubs\n',
    ),
  };
  for (final MapEntry(key: name, value: (before, after)) in unusual.entries) {
    test('keeps $name, and changes nothing the second time', () {
      expect(_rewrite(before), after);

      final block = RulesSource.parse(latin1.encode(after)).blocks.single;
      expect(block.contains(_function), isTrue);
    });
  }

  test('bytes that are no UTF-8 stay', () {
    final block = ascii.encode('// wonzy:begin a\n// wonzy:end a\n');
    final output = _rewriteBytes([0xff, 10, ...block, 0xff, 0xfe, 0]);

    expect(output.take(2), [0xff, 10]);
    expect(output.skip(output.length - 4), [10, 0xff, 0xfe, 0]);
  });

  for (final (next, indent) in const [('', ''), ('\n', ''), (' ', ' ')]) {
    test('a byte order mark stays, with "${jsonEncode(next)}" after it', () {
      const mark = [0xef, 0xbb, 0xbf];
      List<int> fileWith(String function) => [
        ...mark,
        ...ascii.encode('$next// wonzy:begin clubs\n$function'),
        ...ascii.encode('// wonzy:end clubs\n'),
      ];
      final expected = fileWith('$indent${_function.single}\n');

      expect(_rewriteBytes(fileWith('')), expected);
      expect(
        RulesSource.parse(expected).blocks.single.contains(_function),
        isTrue,
      );
    });
  }

  test('names that are not ASCII are written as UTF-8', () {
    final source = RulesSource.parse(
      ascii.encode('// wonzy:begin a\n// wonzy:end a\n'),
    );
    final output = source.replace({
      source.blocks.single: ["'ülke 😀'"],
    });

    expect(
      utf8.decode(output),
      "// wonzy:begin a\n'ülke 😀'\n// wonzy:end a\n",
    );
    final block = RulesSource.parse(
      utf8.encode(
        '// wonzy:begin a\n'
        "function aFields() { return ['ülke 😀']; }\n"
        '// wonzy:end a\n',
      ),
    ).blocks.single;
    expect(block.literals, ["'ülke 😀'"]);
    expect(
      block.contains(["function aFields() { return ['ülke 😀']; }"]),
      isTrue,
    );
  });

  test('a block without a new function stays', () {
    const text = '''
// wonzy:begin a
function aFields() {
  return ["b"]
}
// wonzy:end a
// wonzy:begin clubs
// wonzy:end clubs
''';
    final source = RulesSource.parse(utf8.encode(text));
    final output = source.replace({source.blocks.last: _function});

    expect(source.blocks.map((block) => (block.name, block.line)), [
      ('a', 1),
      ('clubs', 6),
    ]);
    expect(
      utf8.decode(output),
      text.replaceFirst('in clubs\n', 'in clubs\n${_function.single}\n'),
    );
  });

  test('a string and a note about something else are no markers', () {
    const text = r'''
/* Written by wonzy.
   Start with the clubs. */
// dart run wonzy_firebase_generator:rules --file=firestore.rules
// TODO(wonzy): begin again
// wonzy: why is this here?
function wonzyBegin() { return true; }
let a = 'it\'s /* no comment'; let b = "// wonzy:begin clubs";
''';
    expect(RulesSource.parse(utf8.encode(text)).blocks, isEmpty);
  });

  test('a comment in a string does not hide the markers after it', () {
    const text = '''
let a = '/*'; let b = "/*"; // it's
// wonzy:begin clubs
// wonzy:end clubs
let c = '*/';
''';
    expect(RulesSource.parse(utf8.encode(text)).blocks.single.line, 2);
  });

  for (final text in const [
    '  \n\t\n',
    'function clubsFields() { return []; }',
    'function clubsFields(){return["name",\'it\\\'s\',]}',
    "function clubsFields()\n{\n  return [\n    'name',\n    'a'\n  ];\n}\n",
  ]) {
    test('the function is replaced however it is formatted: $text', () {
      expect(
        _rewrite('// wonzy:begin clubs\n$text\n// wonzy:end clubs\n'),
        '// wonzy:begin clubs\n${_function.single}\n// wonzy:end clubs\n',
      );
    });
  }
}
