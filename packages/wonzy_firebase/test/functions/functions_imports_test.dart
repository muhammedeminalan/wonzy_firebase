import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('src/functions does not use another product', () {
    final files = Directory('lib/src/functions')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
    final imports = [
      for (final file in files)
        for (final line in file.readAsLinesSync())
          if (line.startsWith('import ')) line,
    ];
    final own = RegExp(
      "'(dart:|package:(cloud_functions|flutter|meta|wonzy_firebase_core)/"
      '|package:wonzy_firebase/src/(core|functions)/)',
    );

    expect(files, isNotEmpty);
    expect(imports.where((line) => !own.hasMatch(line)), isEmpty);
  });

  test('the main library does not bring Functions into every app', () {
    for (final library in ['wonzy_firebase', 'firestore', 'core']) {
      expect(
        File('lib/$library.dart').readAsStringSync(),
        isNot(contains('functions')),
        reason: library,
      );
    }
  });
}
