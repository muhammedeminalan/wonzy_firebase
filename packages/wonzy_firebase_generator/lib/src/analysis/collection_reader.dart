import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:wonzy_firebase_generator/src/analysis/collection_path_parser.dart';
import 'package:wonzy_firebase_generator/src/analysis/dart_names.dart';
import 'package:wonzy_firebase_generator/src/analysis/diagnostics.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// Reads the `@FireCollection` [annotation] of [element].
CollectionSpec readCollection(ClassElement element, DartObject annotation) {
  final path = annotation.getField('path')?.toStringValue() ?? '';
  final accessor = annotation.getField('accessor')?.toStringValue();
  if (accessor != null && !isPublicDartName(accessor)) {
    throw invalid(
      element,
      'The accessor `$accessor` of ${element.name} is not a public Dart name.',
      fix: "Write a name such as accessor: 'clubPosts'.",
    );
  }
  try {
    return CollectionSpec(
      path: parseCollectionPath(path),
      softDelete: annotation.getField('softDelete')?.toBoolValue() ?? false,
      accessor: accessor,
    );
  } on FormatException catch (error) {
    throw invalid(
      element,
      'The path `$path` of ${element.name} ${error.message}.',
      fix: "Write a path such as 'clubs' or 'clubs/{clubId}/posts'.",
    );
  }
}
