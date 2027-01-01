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
  field('FireField');

  const FireAnnotation(this.className);

  /// The name of the class in `wonzy_firebase`.
  final String className;

  /// The value of this annotation on [element], or `null` without one.
  ///
  /// Compares the name and the package: another package may have a class with
  /// the same name. Throws when the annotation itself has an error.
  DartObject? valueOn(Element element) {
    for (final annotation in element.metadata.annotations) {
      final value = annotation.computeConstantValue();
      // Without a value, the constructor still tells whose annotation it is.
      final type = value?.type?.element ?? annotation.element?.enclosingElement;
      if (type == null || !_matches(type)) continue;
      if (value != null) return value;
      throw invalid(
        element,
        'The annotation @$className on ${element.displayName} has an error.',
        fix: 'Pass constant values of the types that it declares.',
      );
    }
    return null;
  }

  bool _matches(Element type) =>
      type.name == className && isInPackage(type, const {'wonzy_firebase'});
}

/// Whether one of [packages] declares [element].
bool isInPackage(Element element, Set<String> packages) {
  final uri = element.library?.uri;
  return uri != null &&
      uri.isScheme('package') &&
      packages.contains(uri.pathSegments.first);
}
