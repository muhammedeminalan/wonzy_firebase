import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:wonzy_firebase_generator/src/analysis/annotation_reader.dart';
import 'package:wonzy_firebase_generator/src/analysis/diagnostics.dart';
import 'package:wonzy_firebase_generator/src/analysis/model_property.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// What the annotations of [property] allow, whose type is [type].
///
/// Throws when a limit cannot be checked for the type, or allows nothing.
LimitsSpec readLimits(ModelProperty property, TypeSpec type) {
  final ModelProperty(:element, :fullName, :rules) = property;
  for (final rule in rules.keys) {
    final isForNumbers =
        rule == FireAnnotation.min || rule == FireAnnotation.max;
    if (isForNumbers ? _isNumber(type) : _hasLength(type)) continue;
    throw invalid(
      element,
      '$fullName has @${rule.className}, but the type `${property.type}` '
      '${isForNumbers ? 'is no number' : 'has no length'}.',
      fix: isForNumbers
          ? 'Remove it: it is for an int, a double or a num.'
          : 'Remove it: it is for a String, a List, a Set or a Map.',
    );
  }
  num? number(FireAnnotation rule) {
    final annotation = rules[rule];
    if (annotation == null) return null;
    final value = annotation.getField('value');
    final number = value?.toIntValue() ?? value?.toDoubleValue();
    if (number != null) return number;
    throw invalid(
      element,
      '$fullName has @${rule.className} with a value that is not known when '
      'the code is generated.',
      fix:
          'Pass a number. A value such as `kIsWeb` is known only when the app '
          'is compiled, and generated code does not exist yet.',
    );
  }

  final limits = LimitsSpec(
    min: number(FireAnnotation.min),
    max: number(FireAnnotation.max),
    maxLength: number(FireAnnotation.maxLength)?.toInt(),
    isNotEmpty: rules.containsKey(FireAnnotation.notEmpty),
  );
  final LimitsSpec(:min, :max, :maxLength) = limits;
  for (final limit in [?min, ?max]) {
    if (limit.isFinite) continue;
    throw invalid(
      element,
      '$fullName has the limit $limit, which is no number to compare with.',
      fix: 'Use a finite number, or remove the annotation.',
    );
  }
  final isInteger = switch (type) {
    ScalarTypeSpec(:final kind) => kind == ScalarKind.integer,
    _ => false,
  };
  if (min != null &&
      max != null &&
      (isInteger ? min.ceil() > max.floor() : min > max)) {
    throw invalid(
      element,
      '$fullName must be at least $min and at most $max, which no '
      '${isInteger ? 'int' : 'number'} is.',
      fix: 'Correct @Min or @Max.',
    );
  }
  if (maxLength != null && maxLength < 1) {
    throw invalid(
      element,
      '$fullName has @MaxLength($maxLength), so it would always be empty.',
      fix: 'Use 1 or more.',
    );
  }
  return limits;
}

/// Throws when [property], which is no field of the document, has a limit.
void checkHasNoLimits(ModelProperty property) {
  final ModelProperty(:element, :fullName, :rules) = property;
  if (rules.isEmpty) return;
  throw invalid(
    element,
    '$fullName has @${rules.keys.first.className}, but a write does not '
    'contain it.',
    fix: 'Remove the annotation. Only fields that the model stores have one.',
  );
}

/// Throws when a limit in [model] is at a place that nobody reads, so that it
/// would be ignored without a word.
///
/// [properties] are what the generator reads: the fields, and the parameters of
/// the unnamed constructor.
void checkLimitPlaces(ClassElement model, List<ModelProperty> properties) {
  final read = {for (final property in properties) property.name: property};
  for (final variable in [
    ...model.fields,
    for (final constructor in model.constructors)
      ...constructor.formalParameters,
  ]) {
    final property = read[variable.displayName];
    if (variable == property?.parameter) continue;
    final rule = variable is FieldElement
        ? _unreadLimit(variable, property)
        : _unreadLimit(variable, null);
    if (rule == null) continue;
    throw invalid(
      variable,
      '${model.name}.${variable.displayName} has @${rule.className} at a place '
      'where it has no effect.',
      fix: property == null
          ? 'Remove it: the generator stores no field of this name.'
          : 'Move it to the field, or to the unnamed constructor.',
    );
  }
  for (final other in [
    for (final type in model.allSupertypes) type.element,
    for (final constructor in model.constructors)
      ?constructor.redirectedConstructor?.enclosingElement,
  ]) {
    for (final field in other.fields) {
      final property = read[field.displayName];
      if (property == null) continue;
      final rule = _unreadLimit(field, property);
      if (rule == null) continue;
      throw invalid(
        property.element,
        '${property.fullName} has no @${rule.className}, but the field of '
        '${other.name} has one.',
        fix: 'Repeat it here: only annotations of ${model.name} are read.',
      );
    }
  }
}

/// The first limit of [element] that [property] does not have.
FireAnnotation? _unreadLimit(Element element, ModelProperty? property) =>
    FireAnnotation.rules
        .where((rule) => !(property?.rules.containsKey(rule) ?? false))
        .where((rule) => rule.valueOn(element) != null)
        .firstOrNull;

/// Whether a field of the `@FireModel()` class [model] has a limit, or a field
/// of a model inside of it.
///
/// It says so for a field that is not stored too, which does no harm. What
/// counts is that every library gets the same answer for a class.
bool hasRules(ClassElement model) {
  final seen = <ClassElement>{};
  bool visit(ClassElement element) {
    if (!seen.add(element)) return false;
    final variables = [
      ...element.fields,
      ...?element.unnamedConstructor?.formalParameters,
    ];
    return variables.any(_hasLimit) ||
        variables.expand((variable) => _modelsIn(variable.type)).any(visit);
  }

  return visit(model);
}

bool _hasLimit(Element element) =>
    FireAnnotation.rules.any((rule) => rule.valueOn(element) != null);

Iterable<ClassElement> _modelsIn(DartType type) sync* {
  if (type is! InterfaceType) return;
  final element = type.element;
  if (element is ClassElement &&
      FireAnnotation.model.valueOn(element) != null) {
    yield element;
  }
  yield* type.typeArguments.expand(_modelsIn);
}

bool _isNumber(TypeSpec type) => switch (type) {
  ScalarTypeSpec(:final kind) =>
    kind == ScalarKind.integer ||
        kind == ScalarKind.decimal ||
        kind == ScalarKind.number,
  _ => false,
};

bool _hasLength(TypeSpec type) => switch (type) {
  ScalarTypeSpec(:final kind) => kind == ScalarKind.string,
  ListTypeSpec() || SetTypeSpec() || MapTypeSpec() => true,
  EnumTypeSpec() || ModelTypeSpec() => false,
};
