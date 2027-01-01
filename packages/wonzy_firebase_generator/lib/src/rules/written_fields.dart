import 'package:wonzy_firebase_generator/src/specs.dart';

/// The fields that `wonzy_firebase` writes by itself, in every document of a
/// collection.
///
/// They are called like the parameters of `MetaFields`, which can rename them.
/// That happens at run time, so the generator never sees it.
enum MetaField {
  /// When the document was created.
  createdAt(onlySoftDelete: false),

  /// When the document was changed last.
  updatedAt(onlySoftDelete: false),

  /// Whether the document is soft deleted.
  isDeleted(onlySoftDelete: true),

  /// When the document was soft deleted.
  deletedAt(onlySoftDelete: true),

  /// Who soft deleted the document.
  deletedBy(onlySoftDelete: true);

  const MetaField({required this.onlySoftDelete});

  /// Whether only collections with soft delete have the field.
  final bool onlySoftDelete;
}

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
    for (final field in MetaField.values)
      if (collection.softDelete || !field.onlySoftDelete)
        renamed[field] ?? field.name,
  ];
  return [
    for (final FieldSpec(:storedName) in model.fields)
      if (!metaFields.contains(storedName)) storedName,
    ...metaFields,
  ];
}
