import 'dart:isolate';

import 'package:test/test.dart';
// ignore: unused_import, the library has no members yet
import 'package:wonzy_firebase_generator/wonzy_firebase_generator.dart';

void main() {
  test('the entry library resolves inside this package', () async {
    final uri = await Isolate.resolvePackageUri(
      Uri.parse(
        'package:wonzy_firebase_generator/wonzy_firebase_generator.dart',
      ),
    );

    expect(
      uri?.path,
      endsWith(
        'packages/wonzy_firebase_generator/lib/wonzy_firebase_generator.dart',
      ),
    );
  });
}
