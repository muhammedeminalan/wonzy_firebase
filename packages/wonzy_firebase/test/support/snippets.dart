import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Fails when [document] has a Dart block that is not in [source], a test that
/// compiles and runs it. Both are paths in this package.
void expectSnippets(String document, {required String source}) {
  // The formatter breaks lines, and adds a comma where it does.
  String withoutSpaces(String text) => text
      .replaceAll(RegExp(r'\s'), '')
      .replaceAllMapped(RegExp(r',([)\]}])'), (match) => match[1]!);
  final here = withoutSpaces(File(source).readAsStringSync());
  final blocks = RegExp(
    r'```dart\n(.*?)```',
    dotAll: true,
  ).allMatches(File(document).readAsStringSync()).map((match) => match[1]!);

  expect(blocks, isNotEmpty);
  for (final block in blocks) {
    // The imports of a test are sorted, with others in between.
    final parts = block.startsWith('import ') ? block.split('\n') : [block];
    for (final part in parts) {
      expect(here.contains(withoutSpaces(part)), isTrue, reason: part);
    }
  }
}

/// Fails when [document] does not have [text].
void expectText(String document, String text) =>
    expect(File(document).readAsStringSync(), contains(text));
