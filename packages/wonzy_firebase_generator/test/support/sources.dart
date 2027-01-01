import 'dart:io';

/// What the library of a model imports, for the in-memory builds of the tests.
///
/// The annotations and the helpers are the real files of `wonzy_firebase`, so
/// the tests notice when they move or change. `cloud_firestore` and the runtime
/// need Flutter, which a pure Dart test cannot load: they are stubs.
final Map<String, String> runtimeSources = {
  for (final directory in ['annotations', 'codegen'])
    for (final file in Directory(
      '../wonzy_firebase/lib/src/$directory',
    ).listSync().whereType<File>())
      'wonzy_firebase|lib/src/$directory/${file.uri.pathSegments.last}': file
          .readAsStringSync(),
  'wonzy_firebase|lib/wonzy_firebase.dart': '''
export 'src/annotations/annotations.dart';
export 'src/codegen/codegen_version.dart';
export 'src/codegen/field_readers.dart';

class FireDoc {
  const FireDoc({required this.id, required this.path, required this.data});
  final String id;
  final String path;
  final Map<String, Object?> data;
}
''',
  'cloud_firestore|lib/cloud_firestore.dart': '''
class GeoPoint {}
class Blob {}
class Timestamp {}
class DocumentReference<T extends Object?> {}
''',
};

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
