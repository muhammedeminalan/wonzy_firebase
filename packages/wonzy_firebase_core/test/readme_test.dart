import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';

import '../example/main.dart' as example;

void main() {
  test('the example runs', () {
    final printed = <String>[];
    runZoned(
      example.main,
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => printed.add(line),
      ),
    );
    expect(printed, [
      'There are 3 clubs.',
      'That did not work (offline): There is no network.',
    ]);
  });

  test('the README shows code of the example', () {
    String withoutSpaces(String text) => text.replaceAll(RegExp(r'\s'), '');
    final block = RegExp(
      r'```dart\n(switch.*?)```',
      dotAll: true,
    ).firstMatch(File('README.md').readAsStringSync())![1]!;
    expect(
      withoutSpaces(File('example/main.dart').readAsStringSync()),
      contains(withoutSpaces(block)),
    );
  });
}
