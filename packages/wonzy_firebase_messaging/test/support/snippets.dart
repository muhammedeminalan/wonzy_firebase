import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Fails when [document] has a Dart block that is in none of [sources], tests
/// that compile and run it. All are paths in this package.
void expectSnippets(String document, {required List<String> sources}) {
  final blocks = RegExp(
    r'```dart\n(.*?)```',
    dotAll: true,
  ).allMatches(File(document).readAsStringSync()).map((match) => match[1]!);

  expect(blocks, isNotEmpty);
  for (final block in blocks) {
    // The imports of a test are sorted, with others in between.
    final parts = block.startsWith('import ') ? block.split('\n') : [block];
    for (final part in parts) {
      expectCode(part, sources: sources);
    }
  }
}

/// Fails when [code] is in none of [sources].
void expectCode(String code, {required List<String> sources}) => expect(
  sources.any(
    (source) => _withoutSpaces(
      File(source).readAsStringSync(),
    ).contains(_withoutSpaces(code)),
  ),
  isTrue,
  reason: code,
);

/// The formatter breaks lines, and adds a comma where it does.
String _withoutSpaces(String text) => text
    .replaceAll(RegExp(r'\s'), '')
    .replaceAllMapped(RegExp(r',([)\]}])'), (match) => match[1]!);

/// Fails when [document] does not have [text].
void expectText(String document, String text) =>
    expect(File(document).readAsStringSync(), contains(text));
