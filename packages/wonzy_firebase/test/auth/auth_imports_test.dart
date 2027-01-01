import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('src/auth does not use another product', () {
    final files = Directory('lib/src/auth')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
    final forbidden = [
      for (final file in files)
        for (final word in ['/firestore/', 'cloud_firestore', '/storage/'])
          if (file.readAsStringSync().contains(word)) '${file.path}: $word',
    ];

    expect(files, isNotEmpty);
    expect(forbidden, isEmpty);
  });

  test('the main library does not bring Auth into every app', () {
    for (final library in ['wonzy_firebase', 'firestore', 'core']) {
      expect(
        File('lib/$library.dart').readAsStringSync(),
        isNot(contains('auth')),
        reason: library,
      );
    }
  });
}
