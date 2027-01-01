import 'package:wonzy_firebase_generator/src/emitters/dart_string.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// The constant map with the rules of all fields of [model], which is empty
/// when it has none.
String emitModelRules(ModelSpec model) {
  final entries = [
    for (final field in model.fields)
      if (emitRules(field) case final rules?)
        '${dartString(field.storedName)}: $rules',
  ];
  return 'const {${entries.join(', ')}}';
}

/// The rules of [field], for a place where everything is constant, or `null`
/// when every value is allowed.
String? emitRules(FieldSpec field) => _rules(field.type, field.limits);

String? _rules(TypeSpec type, LimitsSpec limits) {
  final LimitsSpec(:min, :max, :maxLength, :isNotEmpty) = limits;
  final items = switch (type) {
    ListTypeSpec(:final item) ||
    SetTypeSpec(:final item) ||
    MapTypeSpec(value: final item) => _rules(item, const LimitsSpec()),
    _ => null,
  };
  final arguments = [
    if (min != null) 'min: $min',
    if (max != null) 'max: $max',
    if (maxLength != null) 'maxLength: $maxLength',
    if (isNotEmpty) 'isNotEmpty: true',
    if (items != null) 'items: $items',
    if (type case ModelTypeSpec(:final code, hasRules: true))
      'fields: ${rulesOf(code)}',
  ];
  return arguments.isEmpty ? null : 'FieldRules(${arguments.join(', ')})';
}

/// The generated function with the rules of the `@FireModel()` class [model],
/// which may start with an import prefix.
String rulesOf(String model) => '${converterOf(model)}.fireRules';
