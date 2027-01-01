import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:wonzy_firebase_generator/src/analysis/diagnostics.dart';

/// The annotations that the generator knows.
enum FireAnnotation {
  /// `@FireCollection('clubs')`
  collection('FireCollection'),

  /// `@FireModel()`
  model('FireModel'),

  /// `@FireId()`
  id('FireId'),

  /// `@FireField(name: 'x')`
  field('FireField'),

  /// `@Min(1)`
  min('Min'),

  /// `@Max(5)`
  max('Max'),

  /// `@MaxLength(20)`
  maxLength('MaxLength'),

  /// `@NotEmpty()`
  notEmpty('NotEmpty');

  const FireAnnotation(this.className);

  /// Those that limit what a write may contain.
  static const List<FireAnnotation> rules = [min, max, maxLength, notEmpty];

  /// The name of the class in `wonzy_firebase`.
  final String className;

  /// The value of this annotation on [element], or `null` without one.
  ///
  /// Compares the name and the package: another package may have a class with
  /// the same name. Throws when the annotation itself has an error, or is there
  /// twice.
  DartObject? valueOn(Element element) {
    DartObject? found;
    for (final annotation in element.metadata.annotations) {
      final value = annotation.computeConstantValue();
      // Without a value, the constructor still tells whose annotation it is.
      final type = value?.type?.element ?? annotation.element?.enclosingElement;
      if (type == null || !_matches(type)) continue;
      if (value == null) {
        throw invalid(
          element,
          'The annotation @$className on ${element.displayName} has an error.',
          fix: 'Pass constant values of the types that it declares.',
        );
      }
      if (found != null) {
        throw invalid(
          element,
          '${element.displayName} has @$className twice.',
          fix: 'Keep one.',
        );
      }
      found = value;
    }
    return found;
  }

  bool _matches(Element type) =>
      type.name == className && isInPackage(type, const {'wonzy_firebase'});
}

/// The code of the value that `@Default(...)` of freezed gives [parameter], or
/// `null` without one.
///
/// It is the code inside of the annotation, which is a constant only there.
String? freezedDefaultOf(FormalParameterElement parameter) {
  for (final annotation in parameter.metadata.annotations) {
    final type = annotation.computeConstantValue()?.type?.element;
    if (type == null || type.name != 'Default') continue;
    if (!isInPackage(type, const {'freezed_annotation'})) continue;
    final source = annotation.toSource();
    final start = source.indexOf('(');
    // Without a bracket it is a constant such as `@zero`, which has no code.
    return start < 0 ? null : source.substring(start + 1, source.length - 1);
  }
  return null;
}

/// Whether [element] has an annotation that lets freezed complete it.
bool isFreezed(ClassElement element) => element.metadata.annotations.any((it) {
  final type = it.computeConstantValue()?.type?.element;
  return type != null &&
      type.name == 'Freezed' &&
      isInPackage(type, const {'freezed_annotation'});
});

/// Whether one of [packages] declares [element].
bool isInPackage(Element element, Set<String> packages) =>
    packages.contains(packageOf(element));

/// The package that declares [element], or `null` for one of the SDK.
///
/// `build` gives a file outside of `lib/` an address such as
/// `asset:app/test/club.dart`.
String? packageOf(Element element) {
  final uri = element.library?.uri;
  if (uri == null || !uri.isScheme('package') && !uri.isScheme('asset')) {
    return null;
  }
  return uri.pathSegments.first;
}
