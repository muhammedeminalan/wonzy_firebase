import 'package:wonzy_firebase_generator/src/emitters/dart_string.dart';
import 'package:wonzy_firebase_generator/src/emitters/rule_emitter.dart';
import 'package:wonzy_firebase_generator/src/emitters/value_emitter.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// The class with a getter for every stored field of [model], which filters,
/// sort orders and changes use.
String emitFields(ModelSpec model) {
  final ModelSpec(:name, :collection, :fields) = model;
  if (collection == null) return _fieldRef(model);
  final getters = fields.map((field) {
    final path = '[${dartString(field.storedName)}]';
    return _getter(model, field, path, isConstant: true);
  });
  return '''
/// The fields of [$name].
final class ${name}Fields extends TypedFields {
  /// Creates the fields.
  const ${name}Fields();
${getters.join()}}''';
}

/// A map that is nullable in one model may not be so in another one, which is
/// why its type is a parameter.
String _fieldRef(ModelSpec model) {
  final ModelSpec(:name, :fields, :hasRules) = model;
  final rules = hasRules
      ? ', rules: const FieldRules(fields: ${rulesOf(name)})'
      : '';
  final getters = fields.map((field) {
    final path = 'pathOf(${dartString(field.storedName)})';
    return _getter(model, field, path, isConstant: false);
  });
  return '''
/// The fields of [$name] inside of a document.
final class ${fieldRefOf(name)}<V extends $name?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const ${fieldRefOf(name)}(super.segments) : super(encode: _encode$rules);

  static Object? _encode($name? \$value) =>
      \$value == null ? null : _\$${name}ToMap(\$value);
${getters.join()}}''';
}

String _getter(
  ModelSpec model,
  FieldSpec field,
  String path, {
  required bool isConstant,
}) {
  final FieldSpec(:name, :type) = field;
  final code = codeOf(type);
  final (className, arguments, converter) = switch (type) {
    ListTypeSpec(:final item) || SetTypeSpec(:final item) => (
      'ListFieldRef',
      '${codeOf(item)}, $code',
      _converter('encodeItem', item),
    ),
    ModelTypeSpec(code: final model) => (fieldRefOf(model), code, ''),
    _ => ('FieldRef', code, _converter('encode', type)),
  };
  // The class for the fields of a model knows the rules by itself.
  final rules = type is ModelTypeSpec ? null : emitRules(field);
  final constantRules = rules == null ? '' : ', rules: const $rules';
  final value = !isConstant
      ? '$className($path$converter$constantRules)'
      // The constructor for lists is no constant, and neither is a closure.
      : className == 'ListFieldRef' || converter.contains('=>')
      ? '$className(const $path$converter$constantRules)'
      : 'const $className($path$converter'
            '${rules == null ? '' : ', rules: $rules'})';
  return '''

  /// [${model.name}.$name]
  $className<$arguments> get $name => $value;
''';
}

/// The argument that converts a value, or nothing when it is stored as it is.
///
/// The runtime does not call it for `null`.
String _converter(String label, TypeSpec type) {
  if (type is EnumTypeSpec) return ', $label: $enumWriter';
  final value = type.isNullable ? r'$value!' : r'$value';
  final code = emitWriteNonNull(type, value);
  return code == value ? '' : ', $label: (\$value) => $code';
}
