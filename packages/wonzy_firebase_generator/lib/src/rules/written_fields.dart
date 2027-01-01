import 'package:wonzy_firebase_generator/src/specs.dart';

/// The names of all fields that a document in the collection of [model] can
/// have after `wonzy_firebase` wrote it: those of the model in the order of
/// their declaration, and then the meta fields.
///
/// These are top level names. What is inside of a map is not part of them.
/// [renamed] has the meta fields whose name was changed in the `FireConfig`.
List<String> writtenFields(
  ModelSpec model,
  CollectionSpec collection, {
  Map<MetaField, String> renamed = const {},
}) {
  final metaFields = [
    for (final field in collection.metaFields) renamed[field] ?? field.name,
  ];
  return [
    for (final FieldSpec(:storedName) in model.fields)
      if (!metaFields.contains(storedName)) storedName,
    ...metaFields,
  ];
}
