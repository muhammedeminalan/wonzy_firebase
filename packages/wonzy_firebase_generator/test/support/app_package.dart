import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'sources.dart';

/// A package on disk that depends on the real `wonzy_firebase`, as after
/// `pub get`. It is deleted after the test.
///
/// `cloud_firestore` is a stub, because analyzing all of Flutter takes seconds.
/// The package is in the directory [path], seen from the one with `.dart_tool/`.
/// In a workspace these are two.
Future<Directory> createApp(
  Map<String, String> files, {
  String path = '.',
}) async {
  // `Directory.current` is a path without links too.
  final temp = Directory(
    Directory.systemTemp
        .createTempSync('wonzy_rules')
        .resolveSymbolicLinksSync(),
  );
  addTearDown(() => temp.deleteSync(recursive: true));
  final app = p.normalize(p.join(temp.path, path));

  void write(String file, String content) => File(file)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(content);

  final stub = p.join(temp.path, 'cloud_firestore');
  write(
    p.join(stub, 'lib', 'cloud_firestore.dart'),
    runtimeSources['cloud_firestore|lib/cloud_firestore.dart']!,
  );
  write(
    p.join(temp.path, '.dart_tool', 'package_config.json'),
    jsonEncode({
      'configVersion': 2,
      'packages': [
        for (final MapEntry(key: name, value: root) in {
          'app': p.toUri(app),
          'cloud_firestore': p.toUri(stub),
          'meta': await _rootOf('meta'),
          'wonzy_firebase': p.toUri(p.absolute('..', 'wonzy_firebase')),
        }.entries)
          {
            'name': name,
            'rootUri': '$root',
            'packageUri': 'lib/',
            'languageVersion': '3.10',
          },
      ],
    }),
  );
  write(p.join(app, 'pubspec.yaml'), 'name: app\n');
  files.forEach((file, content) => write(p.join(app, file), content));
  return Directory(app);
}

Future<Uri> _rootOf(String package) async {
  final library = Uri.parse('package:$package/$package.dart');
  return (await Isolate.resolvePackageUri(library))!.resolve('..');
}
