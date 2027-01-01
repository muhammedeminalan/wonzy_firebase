// Every page for users of the packages is there in English and in Turkish. The
// code is the same in both, also its texts and comments, so one page cannot
// change without the other.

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

/// The level of every heading, such as `##`.
List<String> _headingsOf(String text) => [
  for (final match in RegExp(
    '^#+(?= )',
    multiLine: true,
  ).allMatches(text.replaceAll(_codeBlock, '')))
    match[0]!,
];

void main() {
  final packages = [
    for (final entry in Directory('..').listSync())
      if (File('${entry.path}/pubspec.yaml').existsSync())
        'packages/${entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty)}',
  ];
  final readmes = [for (final package in packages) '$package/README.md'];
  final guides = [
    for (final package in packages)
      if (Directory('../../$package/doc') case final doc when doc.existsSync())
        for (final guide in doc.listSync())
          if (!guide.path.endsWith('.tr.md'))
            '$package/doc/${guide.uri.pathSegments.last}',
  ];

  test('there are packages and guides to compare', () {
    expect(readmes, contains('packages/wonzy_firebase/README.md'));
    expect(guides, contains('packages/wonzy_firebase/doc/auth.md'));
  });

  for (final page in ['README.md', ...readmes, ...guides]) {
    final turkishPage = page.replaceFirst(RegExp(r'md$'), 'tr.md');

    group(page, () {
      test('has the same code and the same sections in Turkish', () {
        final english = _read(page).replaceFirst(_turkishPart, '');
        final turkish = _read(turkishPage);

        expect(_codeOf(turkish), _codeOf(english));
        expect(_headingsOf(turkish), _headingsOf(english));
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
