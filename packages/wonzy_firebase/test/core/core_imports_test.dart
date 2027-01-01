import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _directive = RegExp(
  r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

bool _isAllowed(String uri) =>
    uri.startsWith('dart:') ||
    uri == 'package:meta/meta.dart' ||
    uri.startsWith('package:wonzy_firebase/src/core/') ||
    !uri.contains(':') && !uri.startsWith('../');

void main() {
  test('src/core imports only Dart, meta and itself', () {
    final files = Directory('lib/src/core')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
    final forbidden = [
      for (final file in files)
        for (final match in _directive.allMatches(file.readAsStringSync()))
          if (match.group(1) case final uri? when !_isAllowed(uri))
            '${file.path}: $uri',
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
    expect(_isAllowed('package:wonzy_firebase/src/auth/a.dart'), isFalse);
    expect(_isAllowed('../auth/a.dart'), isFalse);
  });
}
