// Every README and every guide is there in English and in Turkish, with the
// same code, also its texts and comments, and with the same headings, tables,
// lists and paragraphs in the same order. Whether the texts say the same is up
// to the reader. The README of an example is in English only.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _url = 'https://github.com/muhammedeminalan/wonzy_firebase/blob/main/';

/// The short Turkish part in the README of a package: pub.dev shows no other
/// file.
final _turkishPart = RegExp(
  r'^## Türkçe\n.*?(?=^## )',
  multiLine: true,
  dotAll: true,
);

final _codeBlock = RegExp(r'^ *```.*?^ *```$', multiLine: true, dotAll: true);

/// [path] is relative to the repository.
String _read(String path) => File('../../$path').readAsStringSync();

List<String> _codeOf(String text) => [
  for (final match in _codeBlock.allMatches(text)) match[0]!,
];

final _heading = RegExp('^#+(?= )');
final _listItem = RegExp(r'^ *(-|\d+\.) ');

/// What [text] is made of, in order: the level of a heading, the code of a
/// block, and a mark for a row of a table, an item of a list and a paragraph.
List<String> _outlineOf(String text) {
  final outline = <String>[];
  final blocks = _codeOf(text).iterator;
  var isNew = true;
  // A mark in the place of each block, so that no line of code counts.
  for (final line in text.replaceAll(_codeBlock, '```').split('\n')) {
    final heading = _heading.stringMatch(line);
    if (line.trim() == '```') {
      blocks.moveNext();
      outline.add(blocks.current);
    } else if (heading != null) {
      outline.add(heading);
    } else if (line.trimLeft().startsWith('|')) {
      outline.add('row');
    } else if (_listItem.hasMatch(line)) {
      outline.add('item');
    } else if (isNew && line.isNotEmpty) {
      outline.add('paragraph');
    }
    isNew = line.isEmpty || heading != null;
  }
  return outline;
}

void main() {
  final packages = [
    for (final entry in Directory('..').listSync())
      if (File('${entry.path}/pubspec.yaml').existsSync())
        'packages/${entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty)}',
  ];
  final readmes = [for (final package in packages) '$package/README.md'];
  final pages = [
    for (final package in packages)
      if (Directory('../../$package/doc') case final doc when doc.existsSync())
        for (final page in doc.listSync())
          if (page.path.endsWith('.md'))
            '$package/doc/${page.uri.pathSegments.last}',
  ];
  final guides = [
    for (final page in pages)
      if (!page.endsWith('.tr.md')) page,
  ];

  test('there are packages and guides to compare', () {
    expect(readmes, hasLength(greaterThanOrEqualTo(6)));
    expect(
      guides,
      containsAll([
        'packages/wonzy_firebase/doc/auth.md',
        'packages/wonzy_firebase_messaging/doc/background-handler.md',
      ]),
    );
  });

  test('no Turkish guide has lost its English one', () {
    final turkish = pages.where((page) => page.endsWith('.tr.md'));

    expect(guides, containsAll(turkish.map((p) => p.replaceFirst('.tr', ''))));
  });

  for (final page in ['README.md', ...readmes, ...guides]) {
    final turkishPage = page.replaceFirst(RegExp(r'md$'), 'tr.md');

    group(page, () {
      test('is made of the same parts in Turkish', () {
        final english = _read(page).replaceFirst(_turkishPart, '');

        expect(_outlineOf(_read(turkishPage)), _outlineOf(english));
      });

      test('links to the Turkish page, and that one links back', () {
        // On GitHub only, so its links are relative.
        final url = page == 'README.md' ? '' : _url;

        expect(
          _read(page).split('\n')[2],
          '**English** | [Türkçe]($url$turkishPage)',
        );
        expect(
          _read(turkishPage).split('\n')[2],
          '[English]($url$page) | **Türkçe**',
        );
      });
    });
  }

  for (final readme in readmes) {
    test('$readme has a Turkish part with code of the same page', () {
      final text = _read(readme);
      final part = _turkishPart.stringMatch(text) ?? '';
      final rest = text.replaceFirst(_turkishPart, '');

      expect(_codeOf(part), isNotEmpty);
      expect(_codeOf(rest), containsAll(_codeOf(part)));
      expect(part, contains('$_url${readme.replaceFirst('.md', '.tr.md')}'));
    });
  }
}
