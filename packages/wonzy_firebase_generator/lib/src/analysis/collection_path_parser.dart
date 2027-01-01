import 'package:wonzy_firebase_generator/src/analysis/dart_names.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// Checks and reads the path of a collection.
///
/// Throws a [FormatException] whose message completes the sentence "the path
/// ...".
CollectionPath parseCollectionPath(String path) {
  if (path.isEmpty) throw const FormatException('is empty');
  final parts = path.split('/');
  final parentIds = <String>[];
  for (final (index, part) in parts.indexed) {
    if (part.isEmpty) {
      throw const FormatException('has an empty part: remove the extra slash');
    }
    if (part == '.' || part == '..' || _reservedId.hasMatch(part)) {
      throw FormatException('contains `$part`, which Firestore does not allow');
    }
    if (!part.contains('{') && !part.contains('}')) continue;
    if (index.isEven) {
      throw FormatException(
        'has `$part` in the place of a collection, which needs a fixed name',
      );
    }
    final name = _placeholder.firstMatch(part)?.group(1);
    if (name == null || !isPublicDartName(name)) {
      throw FormatException(
        'contains `$part`, which is not a Dart name between braces',
      );
    }
    if (_parameters.contains(name)) {
      throw FormatException(
        'contains `$part`, which is the name of another parameter of the '
        'generated class',
      );
    }
    if (parentIds.contains(name)) {
      throw FormatException('contains `$part` twice');
    }
    parentIds.add(name);
  }
  if (parts.length.isEven) {
    throw const FormatException(
      'belongs to a document: a collection has an odd number of parts',
    );
  }
  return CollectionPath(path, parentIds: parentIds);
}

/// The ids become parameters next to these.
const _parameters = {'fire', 'cache'};

final _placeholder = RegExp(r'^\{(.+)\}$');
final _reservedId = RegExp(r'^__.*__$');
