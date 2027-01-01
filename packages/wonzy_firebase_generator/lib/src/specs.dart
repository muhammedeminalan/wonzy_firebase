/// What the generator knows about the annotated classes.
///
/// Analysis creates these values and emitters read them, so an emitter needs
/// no type of `package:analyzer`. Everything here is immutable.
library;

/// A class that is stored as a document, or as a map inside of one.
final class ModelSpec {
  /// Describes a class.
  ModelSpec({
    required this.name,
    required this.collection,
    required this.idField,
    required List<FieldSpec> fields,
    required List<ArgumentSpec> arguments,
    required this.hasRules,
    this.usesDeprecated = false,
  }) : fields = List.unmodifiable(fields),
       arguments = List.unmodifiable(arguments);

  /// The name of the class.
  final String name;

  /// Where the documents are, or `null` for a map inside of a document.
  final CollectionSpec? collection;

  /// The name of the field with the document id, or `null` without one.
  final String? idField;

  /// The stored fields, in the order of their declaration.
  final List<FieldSpec> fields;

  /// What the unnamed constructor is called with, in its own order.
  final List<ArgumentSpec> arguments;

  /// Whether another model has to ask this one for rules. See
  /// [ModelTypeSpec.hasRules].
  final bool hasRules;

  /// Whether generated code has to use something that is deprecated.
  final bool usesDeprecated;
}

/// What `@FireCollection` says.
final class CollectionSpec {
  /// Describes a collection.
  const CollectionSpec({
    required this.path,
    required this.softDelete,
    required this.accessor,
    required this.metaFields,
  });

  /// Where the documents are.
  final CollectionPath path;

  /// Whether documents are marked as deleted instead of removed.
  final bool softDelete;

  /// The name of the getter or method that returns the collection.
  final String accessor;

  /// The fields that the package writes by itself.
  final List<MetaField> metaFields;

  /// Whether the package writes when a document was created and changed, which
  /// it does unless told otherwise.
  bool get hasBothTimes =>
      metaFields.contains(MetaField.createdAt) &&
      metaFields.contains(MetaField.updatedAt);
}

/// A field that `wonzy_firebase` writes by itself, in the documents of a
/// collection that asks for it.
///
/// They are called like the parameters of `MetaFields`, which can rename them.
/// That happens at run time, so the generator never sees it.
enum MetaField {
  /// When the document was created.
  createdAt(ScalarKind.dateTime, 'DateTime'),

  /// When the document was changed last.
  updatedAt(ScalarKind.dateTime, 'DateTime'),

  /// Whether the document is soft deleted.
  isDeleted(ScalarKind.boolean, 'bool'),

  /// When the document was soft deleted.
  deletedAt(ScalarKind.dateTime, 'DateTime'),

  /// Who soft deleted the document.
  deletedBy(ScalarKind.string, 'String');

  const MetaField(this.kind, this.type);

  /// What is written.
  final ScalarKind kind;

  /// The name of the type in Dart.
  final String type;
}

/// The path of a collection, such as `clubs/{clubId}/posts`.
final class CollectionPath {
  /// Describes a path that was checked before.
  CollectionPath(this.template, {required List<String> parentIds})
    : parentIds = List.unmodifiable(parentIds);

  /// The path as it was written.
  final String template;

  /// The names between braces, in order.
  final List<String> parentIds;
}

/// A field that is stored in the document.
final class FieldSpec {
  /// Describes a field.
  const FieldSpec({
    required this.name,
    required this.storedName,
    required this.type,
    this.limits = const LimitsSpec(),
  });

  /// The name in Dart.
  final String name;

  /// The name in the document.
  final String storedName;

  /// The type of the field.
  final TypeSpec type;

  /// What a write of the field may contain.
  final LimitsSpec limits;
}

/// What the annotations `@Min`, `@Max`, `@MaxLength` and `@NotEmpty` of a field
/// say.
final class LimitsSpec {
  /// Describes limits that fit the type of the field.
  const LimitsSpec({
    this.min,
    this.max,
    this.maxLength,
    this.isNotEmpty = false,
  });

  /// The smallest number.
  final num? min;

  /// The largest number.
  final num? max;

  /// The largest length of a text, a list, a set or a map.
  final int? maxLength;

  /// Whether the length has to be at least 1.
  final bool isNotEmpty;
}

/// One argument of the constructor call that creates a model.
///
/// Arguments that can be left out have no spec.
sealed class ArgumentSpec {
  const ArgumentSpec(this.label);

  /// The name of a named parameter, `null` for a positional one.
  final String? label;
}

/// Passes the document id.
final class IdArgument extends ArgumentSpec {
  /// Passes the document id.
  const IdArgument(super.label);
}

/// Passes the value of a stored field.
final class FieldArgument extends ArgumentSpec {
  /// Passes the value of [field].
  const FieldArgument(
    super.label, {
    required this.field,
    required this.isNullable,
    required this.defaultCode,
  });

  /// The field to read.
  final FieldSpec field;

  /// Whether the parameter accepts `null`. The field itself may not.
  final bool isNullable;

  /// The code of the default value, or `null` without one.
  final String? defaultCode;
}

/// Passes the same code for every document.
final class FixedArgument extends ArgumentSpec {
  /// Passes [code].
  const FixedArgument(super.label, this.code);

  /// An expression that the library of the model can compile.
  final String code;
}

/// The type of a stored value.
sealed class TypeSpec {
  const TypeSpec({required this.isNullable});

  /// Whether `null` is a value of the type.
  final bool isNullable;
}

/// Types that need no information but their name.
enum ScalarKind {
  /// `String`
  string,

  /// `int`
  integer,

  /// `double`
  decimal,

  /// `num`
  number,

  /// `bool`
  boolean,

  /// `DateTime`
  dateTime,

  /// `GeoPoint` of `cloud_firestore`
  geoPoint,

  /// `Blob` of `cloud_firestore`
  blob,

  /// `DocumentReference` of `cloud_firestore`
  reference,
}

/// A single value.
final class ScalarTypeSpec extends TypeSpec {
  /// Describes a single value.
  const ScalarTypeSpec(
    this.kind, {
    required this.typeCode,
    required super.isNullable,
  });

  /// Which type it is.
  final ScalarKind kind;

  /// The type as the library of the model writes it, without a question mark.
  final String typeCode;
}

/// An enum, stored by the name of its value.
final class EnumTypeSpec extends TypeSpec {
  /// Describes an enum.
  const EnumTypeSpec(
    this.code, {
    required this.typeCode,
    required super.isNullable,
  });

  /// The enum as the library of the model writes it, with an import prefix.
  final String code;

  /// Like [code], with type arguments.
  final String typeCode;
}

/// A `List`.
final class ListTypeSpec extends TypeSpec {
  /// Describes a list.
  const ListTypeSpec(this.item, {required super.isNullable});

  /// The type of every item.
  final TypeSpec item;
}

/// A `Set`, stored as a list.
final class SetTypeSpec extends TypeSpec {
  /// Describes a set.
  const SetTypeSpec(this.item, {required super.isNullable});

  /// The type of every item.
  final TypeSpec item;
}

/// A `Map` with `String` keys.
final class MapTypeSpec extends TypeSpec {
  /// Describes a map.
  const MapTypeSpec(this.value, {required super.isNullable});

  /// The type of every value.
  final TypeSpec value;
}

/// Another class with `@FireModel()`.
final class ModelTypeSpec extends TypeSpec {
  /// Describes a nested model.
  const ModelTypeSpec(
    this.code, {
    required this.hasRules,
    required super.isNullable,
  });

  /// The class as the library of the model writes it, with an import prefix.
  final String code;

  /// Whether the class, or a model inside of it, has a field with a limit.
  final bool hasRules;
}

/// The names that are generated at the top of the library of a model called
/// [model], which has documents of its own when it [isCollection].
Set<String> generatedNamesOf(String model, {required bool isCollection}) => {
  '_\$${model}ToMap',
  if (isCollection) ...{
    '_\$${model}FromDoc',
    '${model}Fields',
    '${model}Collection',
    '${model}WonzyFire',
  } else ...{
    '_\$${model}FromMap',
    converterOf(model),
    fieldRefOf(model),
  },
};

/// What the generated code of any model calls by its name in `wonzy_firebase`.
const runtimeNames = {
  'wonzyCodegenV1',
  'FieldRef',
  'FireDoc',
  'FireMapReader',
  'FireValueReader',
  'ListFieldRef',
  'MapFieldRef',
  'TypedCollection',
  'TypedFields',
  'TypedSoftDeleteCollection',
  'WonzyFire',
};

/// What the generated code of a model with a limit calls too.
const ruleNames = {'FieldRules'};

/// What the generated code of a collection without one of the times calls too.
const timesNames = {'FireTimes'};

/// What the generated code of any model calls by its name in `dart:core`.
///
/// The types of fields are not here: a model names them itself.
const coreNames = {'Map', 'MapEntry', 'Object', 'String'};

/// The code of [type], without `dynamic`.
String codeOf(TypeSpec type) {
  final code = switch (type) {
    ScalarTypeSpec(:final typeCode) => typeCode,
    EnumTypeSpec(:final typeCode) => typeCode,
    ListTypeSpec(:final item) => 'List<${codeOf(item)}>',
    SetTypeSpec(:final item) => 'Set<${codeOf(item)}>',
    MapTypeSpec(:final value) => 'Map<String, ${codeOf(value)}>',
    ModelTypeSpec(:final code) => code,
  };
  return type.isNullable ? '$code?' : code;
}

/// The generated extension that converts the `@FireModel()` class [model],
/// which may start with an import prefix.
String converterOf(String model) => '${model}FireModel';

/// The generated class for the fields of the `@FireModel()` class [model],
/// which may start with an import prefix.
String fieldRefOf(String model) => '${model}FieldRef';
