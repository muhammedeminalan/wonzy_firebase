import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:wonzy_firebase_generator/src/analysis/collection_path_parser.dart';
import 'package:wonzy_firebase_generator/src/analysis/dart_names.dart';
import 'package:wonzy_firebase_generator/src/analysis/diagnostics.dart';
import 'package:wonzy_firebase_generator/src/analysis/library_scope.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// Reads the `@FireCollection` [annotation] of [element], whose library sees
/// [scope].
CollectionSpec readCollection(
  ClassElement element,
  DartObject annotation,
  LibraryScope scope,
) {
  final path = _path(element, annotation.getField('path')?.toStringValue());
  final accessor = annotation.getField('accessor')?.toStringValue();
  if (accessor != null && !isPublicDartName(accessor)) {
    throw invalid(
      element,
      'The accessor `$accessor` of ${element.name} is not a public Dart name.',
      fix: _chooseAccessor,
    );
  }
  final name = accessor ?? _accessorOf(path);
  if (name == null) {
    throw invalid(
      element,
      'The path `${path.template}` of ${element.name} does not end with a '
      'word that can be the name of its accessor.',
      fix: _chooseAccessor,
    );
  }
  _checkAccessor(element, name, scope);
  final softDelete = annotation.getField('softDelete')?.toBoolValue() ?? false;
  return CollectionSpec(
    path: path,
    softDelete: softDelete,
    accessor: name,
    metaFields: [
      ..._timesOf(annotation.getField('times')),
      if (softDelete) ...[
        MetaField.isDeleted,
        MetaField.deletedAt,
        MetaField.deletedBy,
      ],
    ],
  );
}

/// The fields of [times], a value of `FireTimes`.
List<MetaField> _timesOf(DartObject? times) => [
  if (times?.getField('hasCreated')?.toBoolValue() ?? true) MetaField.createdAt,
  if (times?.getField('hasUpdated')?.toBoolValue() ?? true) MetaField.updatedAt,
];

/// Ends the messages about accessors.
const _chooseAccessor =
    "Choose one in the annotation, such as accessor: 'clubPosts'.";

CollectionPath _path(ClassElement element, String? path) {
  try {
    return parseCollectionPath(path ?? '');
  } on FormatException catch (error) {
    throw invalid(
      element,
      'The path `$path` of ${element.name} ${error.message}.',
      fix: "Write a path such as 'clubs' or 'clubs/{clubId}/posts'.",
    );
  }
}

/// The last part of [path] as a name: `club-members` becomes `clubMembers`.
String? _accessorOf(CollectionPath path) {
  final part = path.template.split('/').last;
  if (!_words.hasMatch(part)) return null;
  final [first, ...others] = part.split(_separator);
  final name = [
    first[0].toLowerCase() + first.substring(1),
    for (final word in others) word[0].toUpperCase() + word.substring(1),
  ].join();
  return isPublicDartName(name) ? name : null;
}

final _words = RegExp(r'^[a-zA-Z0-9]+([_ -][a-zA-Z0-9]+)*$');
final _separator = RegExp('[_ -]');

/// A member of `WonzyFire` wins over the generated extension, so nobody could
/// use the accessor.
void _checkAccessor(ClassElement element, String name, LibraryScope scope) {
  final fire = scope.lookup('WonzyFire');
  if (fire is! ClassElement) return;
  if (fire.getInterfaceMember(Name(null, name)) == null) return;
  throw invalid(
    element,
    'The accessor `$name` of ${element.name} is hidden by a member of '
    '`WonzyFire`.',
    fix: _chooseAccessor,
  );
}

/// Throws when two of [collections] would get the same accessor.
///
/// Only the collections of one library can be compared. For two libraries Dart
/// reports the clash where both are imported and the accessor is used.
void checkAccessors(Map<ClassElement, CollectionSpec> collections) {
  final owners = <String, ClassElement>{};
  for (final MapEntry(key: element, value: spec) in collections.entries) {
    final owner = owners[spec.accessor];
    if (owner != null) {
      throw invalid(
        element,
        '${owner.name} and ${element.name} both have the accessor '
        '`${spec.accessor}`.',
        fix: _chooseAccessor,
      );
    }
    owners[spec.accessor] = element;
  }
}
