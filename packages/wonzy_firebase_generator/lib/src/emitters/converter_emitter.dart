import 'package:wonzy_firebase_generator/src/emitters/dart_string.dart';
import 'package:wonzy_firebase_generator/src/emitters/rule_emitter.dart';
import 'package:wonzy_firebase_generator/src/emitters/value_emitter.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// The functions that turn [model] into what Firestore stores, and back.
///
/// The map that is written has every field, also those that the runtime
/// writes by itself. `FireConfig` can rename these at run time, so only the
/// runtime can leave them out.
String emitConverters(ModelSpec model) => [
  if (model.collection == null) _fromMap(model) else _fromDoc(model),
  _toMap(model),
  if (model.collection == null) _converter(model),
].join('\n\n');

String _fromDoc(ModelSpec model) {
  final ModelSpec(:name) = model;
  return '''
@wonzyCodegenV1
$name _\$${name}FromDoc(FireDoc \$doc) {
  ${_create(model, r'$doc.data')}
}''';
}

String _fromMap(ModelSpec model) {
  final ModelSpec(:name) = model;
  return '''
@wonzyCodegenV1
$name _\$${name}FromMap(Map<String, Object?> \$map, [FireValueReader? \$place]) {
  ${_create(model, r'$map, $place')}
}''';
}

String _create(ModelSpec model, String source) {
  final fields = model.fields.isEmpty
      ? ''
      : 'final \$fields = FireMapReader(${dartString(model.name)}, $source);';
  final arguments = model.arguments.map((argument) {
    final label = argument.label == null ? '' : '${argument.label}: ';
    return '$label${_argument(argument)}';
  });
  return '$fields return ${model.name}(${arguments.join(', ')});';
}

String _argument(ArgumentSpec argument) {
  switch (argument) {
    case IdArgument():
      return r'$doc.id';
    case FixedArgument(:final code):
      return code;
    case FieldArgument(:final field, :final isNullable, :final defaultCode):
      final reader = '\$fields[${dartString(field.storedName)}]';
      return defaultCode == null
          ? emitRead(field.type, reader, isNullable: isNullable)
          : emitReadOrDefault(
              field.type,
              reader,
              defaultCode,
              isNullable: isNullable,
            );
  }
}

/// Only a whole document is checked here. The map of a model inside of it is
/// used by filters too.
String _toMap(ModelSpec model) {
  final ModelSpec(:name, :collection, :fields) = model;
  final entries = fields.map((field) {
    final value = emitWrite(field.type, '\$model.${field.name}');
    return '${dartString(field.storedName)}: $value';
  });
  final map = '{${entries.join(', ')}}';
  final isChecked =
      collection != null && fields.any((field) => emitRules(field) != null);
  final code = isChecked
      ? 'FieldRules.checked(${dartString(name)}, ${emitModelRules(model)}, '
            '$map,)'
      : map;
  return 'Map<String, Object?> _\$${name}ToMap($name \$model) => $code;';
}

/// The private functions do not exist in the library of another model, which
/// therefore uses these.
String _converter(ModelSpec model) {
  final ModelSpec(:name, :hasRules) = model;
  final rules = hasRules
      ? '''

  /// What a write may contain. The document that contains the model checks it.
  static Map<String, FieldRules> fireRules() => ${emitModelRules(model)};
'''
      : '';
  return '''
/// Stores the model inside of a document.
extension ${converterOf(name)} on $name {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static $name fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _\$${name}FromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _\$${name}ToMap(this);
$rules}''';
}
