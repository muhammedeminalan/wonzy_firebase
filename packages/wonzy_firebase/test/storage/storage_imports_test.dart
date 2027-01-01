import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _directive = RegExp(
  r'^\s*(?:import|export|part)\b[^;]*;',
  multiLine: true,
);
final _quoted = RegExp('''['"]([^'"]+)['"]''');

/// Every URI of the directives in [file], conditional ones included.
Iterable<String> _urisOf(File file) => [
  for (final directive in _directive.allMatches(file.readAsStringSync()))
    for (final uri in _quoted.allMatches(directive.group(0) ?? ''))
      uri.group(1) ?? '',
];

const _own = 'package:wonzy_firebase/';

void main() {
  final files = Directory(
    'lib/src/storage',
  ).listSync(recursive: true).whereType<File>().toList();

  test('src/storage imports no other product of this package', () {
    final others = [
      for (final file in files)
        for (final uri in _urisOf(file))
          if (uri.startsWith(_own) &&
                  !uri.startsWith('${_own}src/core/') &&
                  !uri.startsWith('${_own}src/storage/') ||
              uri.startsWith('../') ||
              uri.startsWith('package:cloud_firestore'))
            '${file.path}: $uri',
    ];

    expect(files, isNotEmpty);
    expect(others, isEmpty);
  });

  test('only the file for devices imports dart:io', () {
    final users = [
      for (final file in files)
        if (_urisOf(file).contains('dart:io')) file.uri.pathSegments.last,
    ];
    final ways = [
      for (final file in files)
        if (_urisOf(file).any((uri) => uri.endsWith('local_file_io.dart')))
          file.readAsStringSync(),
    ];

    expect(users, ['local_file_io.dart']);
    expect(ways, hasLength(1));
    expect(ways.single, contains("if (dart.library.io) 'local_file_io.dart'"));
  });

  test('the main library does not bring Storage', () {
    final main = File('lib/wonzy_firebase.dart');
    final firestore = File('lib/firestore.dart');
    final core = File('lib/core.dart');

    expect([
      ..._urisOf(main),
      ..._urisOf(firestore),
      ..._urisOf(core),
    ], everyElement(isNot(contains('storage'))));
  });
}
