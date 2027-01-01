import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('src/remote_config does not use another product', () {
    final files = Directory('lib/src/remote_config')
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
      "'(dart:|package:"
      '(firebase_core|firebase_remote_config|flutter|meta|wonzy_firebase_core)/'
      '|package:wonzy_firebase/src/(core|remote_config)/)',
    );

    expect(files, isNotEmpty);
    expect(imports.where((line) => !own.hasMatch(line)), isEmpty);
  });

  test('the main library does not bring Remote Config into every app', () {
    for (final library in ['wonzy_firebase', 'firestore', 'core']) {
      expect(
        File('lib/$library.dart').readAsStringSync(),
        isNot(contains('remote_config')),
        reason: library,
      );
    }
  });
}
