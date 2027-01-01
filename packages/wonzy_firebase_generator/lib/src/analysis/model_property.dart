import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:wonzy_firebase_generator/src/analysis/annotation_reader.dart';
import 'package:wonzy_firebase_generator/src/analysis/diagnostics.dart';

/// What a model class says about one value, before its type is read.
final class ModelProperty {
  ModelProperty._({
    required this.element,
    required this.fullName,
    required this.parameter,
    required this.isId,
    required this.rules,
    required DartObject? annotation,
  }) : _annotation = annotation;

  /// Reads a field and the [parameter] that sets it.
  ///
  /// [element] can be the parameter itself, when only that declares a field.
  factory ModelProperty.read(
    VariableElement element, {
    required String className,
    required FormalParameterElement? parameter,
  }) {
    final fullName = '$className.${element.displayName}';
    DartObject? annotation(FireAnnotation annotation) {
      final onElement = annotation.valueOn(element);
      if (parameter == null || parameter == element) return onElement;
      final onParameter = annotation.valueOn(parameter);
      if (onElement != null && onParameter != null) {
        throw invalid(
          element,
          '$fullName has @${annotation.className} twice.',
          fix: 'Keep the one on the field and remove it from the parameter.',
        );
      }
      return onElement ?? onParameter;
    }

    final id = annotation(FireAnnotation.id);
    final field = annotation(FireAnnotation.field);
    if (id != null && field != null) {
      throw invalid(
        element,
        '$fullName has both @FireId() and @FireField().',
        fix: 'Keep one: the document id is not a field of the document.',
      );
    }
    return ModelProperty._(
      element: element,
      fullName: fullName,
      parameter: parameter,
      isId: id != null,
      rules: {for (final rule in FireAnnotation.rules) rule: ?annotation(rule)},
      annotation: field,
    );
  }

  /// The field, which is also the place for messages.
  final VariableElement element;

  /// Such as `Club.name`, for messages.
  final String fullName;

  /// The constructor parameter with the same name.
  final FormalParameterElement? parameter;

  /// Whether it has `@FireId()`.
  final bool isId;

  /// The values of its annotations that limit what a write may contain.
  final Map<FireAnnotation, DartObject> rules;

  final DartObject? _annotation;

  /// The name in Dart.
  String get name => element.displayName;

  /// The type in Dart.
  DartType get type => element.type;

  /// Whether it has `@FireField()`.
  bool get isField => _annotation != null;

  /// Whether `@FireField(ignore: true)` leaves it out.
  bool get isIgnored => _annotation?.getField('ignore')?.toBoolValue() ?? false;

  /// The name that `@FireField(name: ...)` gives it.
  String? get storedName => _annotation?.getField('name')?.toStringValue();
}
