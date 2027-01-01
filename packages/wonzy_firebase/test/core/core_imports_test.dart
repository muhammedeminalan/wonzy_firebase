import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _directive = RegExp(
  r'^\s*(?:import|export|part)\b[^;]*;',
  multiLine: true,
);
final _quoted = RegExp('''['"]([^'"]+)['"]''');

const _dartLibraries = {
  'dart:async',
  'dart:collection',
  'dart:convert',
  'dart:math',
  'dart:typed_data',
};

/// Every URI of the directives in [source], conditional ones included.
Iterable<String> _urisOf(String source) => [
  for (final directive in _directive.allMatches(source))
    for (final uri in _quoted.allMatches(directive.group(0) ?? ''))
      uri.group(1) ?? '',
];

bool _isAllowed(String uri) =>
    _dartLibraries.contains(uri) ||
    uri == 'package:meta/meta.dart' ||
    uri == 'package:wonzy_firebase_core/wonzy_firebase_core.dart' ||
    uri.startsWith('package:wonzy_firebase/src/core/') ||
    !uri.contains(':') && !uri.startsWith('../');

void main() {
  test('src/core imports only Dart, meta, the core package and itself', () {
    final files = Directory('lib/src/core')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
    final forbidden = [
      for (final file in files)
        for (final uri in _urisOf(file.readAsStringSync()))
          if (!_isAllowed(uri)) '${file.path}: $uri',
    ];

    expect(files, isNotEmpty);
    expect(forbidden, isEmpty);
  });

  test('the check knows what is forbidden', () {
    expect(_isAllowed('dart:async'), isTrue);
    expect(_isAllowed('package:wonzy_firebase/src/core/a.dart'), isTrue);
    expect(_isAllowed('a.dart'), isTrue);
    expect(_isAllowed('package:cloud_firestore/cloud_firestore.dart'), isFalse);
    expect(_isAllowed('package:flutter/foundation.dart'), isFalse);
    expect(_isAllowed('dart:ui'), isFalse);
    expect(_isAllowed('package:wonzy_firebase/src/auth/a.dart'), isFalse);
    expect(_isAllowed('../auth/a.dart'), isFalse);
  });

  test('the check sees conditional and wrapped imports', () {
    expect(
      _urisOf("""
import 'a.dart'
    if (dart.library.io) 'package:cloud_firestore/cloud_firestore.dart';
export "b.dart" show B;
"""),
      ['a.dart', 'package:cloud_firestore/cloud_firestore.dart', 'b.dart'],
    );
  });
}
