import 'dart:io';

/// What the library of a model imports, for the in-memory builds of the tests.
///
/// These are the real files of `wonzy_firebase`, so the tests notice when they
/// change. `cloud_firestore` needs Flutter, which a pure Dart test cannot load:
/// it is a stub, and what the runtime does with it stays unresolved.
final Map<String, String> runtimeSources = {
  for (final directory in [
    'lib',
    'lib/src/annotations',
    'lib/src/codegen',
    'lib/src/core',
    'lib/src/firestore',
  ])
    for (final file in Directory(
      '../wonzy_firebase/$directory',
    ).listSync().whereType<File>())
      'wonzy_firebase|$directory/${file.uri.pathSegments.last}': file
          .readAsStringSync(),
  'cloud_firestore|lib/cloud_firestore.dart': '''
class GeoPoint {}
class Blob {}
class Timestamp {}
class DocumentReference<T extends Object?> {}
''',
};

/// What a library with a class of freezed imports.
const freezedImport =
    "import 'package:freezed_annotation/freezed_annotation.dart';";

/// Annotations of freezed. `Default` says what a missing value becomes.
const freezedSources = {
  'freezed_annotation|lib/freezed_annotation.dart': '''
class Assert {
  const Assert(this.condition);
  final String condition;
}
class Default {
  const Default(this.defaultValue);
  final Object? defaultValue;
}
class Freezed {
  const Freezed({this.equal});
  final bool? equal;
}
const freezed = Freezed();
const unfreezed = Freezed(equal: false);
''',
};

/// The path of the library with the model in every test.
const clubPath = 'app|lib/club.dart';

/// The library of a model, with the usual imports in front of [declarations].
String clubLibrary(String declarations, {String imports = ''}) =>
    '''
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';
$imports
part 'club.g.dart';

$declarations
''';
