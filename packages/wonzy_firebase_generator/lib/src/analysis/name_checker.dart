import 'package:analyzer/dart/element/element.dart';
import 'package:wonzy_firebase_generator/src/analysis/annotation_reader.dart';
import 'package:wonzy_firebase_generator/src/analysis/diagnostics.dart';
import 'package:wonzy_firebase_generator/src/analysis/library_scope.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// Checks the names in the generated code of [model], whose library sees
/// [scope].
///
/// Throws when a name that the code needs means something else there, or when a
/// name that it declares is taken.
void checkNames(
  ClassElement model,
  LibraryScope scope, {
  required bool isCollection,
  required bool hasRules,
  required bool hasTimes,
}) {
  for (final name in {
    ...runtimeNames,
    if (hasRules) ...ruleNames,
    if (hasTimes) ...timesNames,
  }) {
    final element = scope.lookup(name);
    if (element == null) {
      throw invalid(
        model,
        'The library of ${model.name} does not see `$name`, which generated '
        'code needs.',
        fix:
            'Import package:wonzy_firebase/wonzy_firebase.dart without a '
            'prefix and without `show`. Use the same minor version of '
            'wonzy_firebase and wonzy_firebase_generator.',
      );
    }
    if (!_isInRuntime(element)) throw _hidden(model, name, 'wonzy_firebase');
  }
  for (final name in coreNames) {
    final element = scope.lookup(name);
    if (element == null || !(element.library?.isDartCore ?? false)) {
      throw _hidden(model, name, 'dart:core');
    }
  }
  for (final name in generatedNamesOf(
    model.displayName,
    isCollection: isCollection,
  )) {
    final element = scope.lookup(name);
    if (element == null || _isGenerated(element)) continue;
    if (element.library == scope.library) {
      throw invalid(
        model,
        'The library of ${model.name} has `$name` already, which is the name '
        'of generated code.',
        fix:
            'Rename it, or rename ${model.name}: generated names start with '
            'the name of the model.',
      );
    }
    // Anything else that is imported is only hidden in this library. The type
    // of a field may still need it, which is checked there.
    if (!_isInRuntime(element)) continue;
    throw invalid(
      model,
      '`$name` would be generated for ${model.name}, but wonzy_firebase has '
      'this name already.',
      fix: 'Rename ${model.name}.',
    );
  }
}

/// Whether [element] is in code that this package generated.
///
/// The builder never sees its own output. Who reads a package from its files
/// does, after a build.
bool _isGenerated(Element element) =>
    element.firstFragment.libraryFragment?.source.contents.data.contains(
      '@wonzyCodegenV1',
    ) ??
    false;

bool _isInRuntime(Element element) =>
    isInPackage(element, const {'wonzy_firebase'});

Exception _hidden(ClassElement model, String name, String owner) => invalid(
  model,
  'Generated code needs the `$name` of $owner, but in the library of '
  '${model.name} this name means something else.',
  fix: 'Rename the other `$name`, or import it with a prefix.',
);
