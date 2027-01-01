import 'package:analyzer/dart/element/element.dart';
import 'package:wonzy_firebase_generator/src/analysis/annotation_reader.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// What the generated part of [library] can name.
///
/// A part has no imports of its own, so it sees what its library imports.
final class LibraryScope {
  /// Looks up names in [library].
  LibraryScope(this.library);

  /// The library that the generated code becomes a part of.
  final LibraryElement library;

  /// The names that are generated in [library], each with its model. They hide
  /// what is imported without a prefix.
  late final Map<String, String> generatedNames = {
    for (final element in library.classes)
      for (final (annotation, isCollection) in const [
        (FireAnnotation.collection, true),
        (FireAnnotation.model, false),
      ])
        if (annotation.valueOn(element) != null)
          for (final name in generatedNamesOf(
            element.displayName,
            isCollection: isCollection,
          ))
            name: element.displayName,
  };

  LibraryFragment get _fragment => library.firstFragment;

  /// The element that [name] stands for without a prefix.
  Element? lookup(String name) => _fragment.scope.lookup(name).getter;

  /// How the library writes [element], such as `Color` or `ui.Color`.
  ///
  /// Empty when the library does not import it, or generated code hides it.
  Iterable<ScopedName> namesOf(Element element) sync* {
    final name = element.displayName;
    if (lookup(name) == element && !generatedNames.containsKey(name)) {
      yield ScopedName._(this, element, null);
    }
    for (final prefix in _fragment.prefixes) {
      if (prefix.scope.lookup(name).getter != element) continue;
      yield ScopedName._(this, element, prefix);
    }
  }
}

/// A name that a library can use.
final class ScopedName {
  const ScopedName._(this._scope, this._element, this._prefix);

  final LibraryScope _scope;
  final Element _element;
  final PrefixElement? _prefix;

  /// The code of the name, such as `Color` or `ui.Color`.
  String get code => switch (_prefix) {
    null => _element.displayName,
    final prefix => '${prefix.displayName}.${_element.displayName}',
  };

  /// The libraries whose [name] has the same prefix here.
  ///
  /// It is generated next to every model that is called like this one, and does
  /// not exist yet when a model is analyzed. Generated code can use it when
  /// exactly the library of this model is left.
  Set<LibraryElement> librariesOf(String name) {
    if (_element.library == _scope.library) return {_scope.library};
    return {
      // What the library declares itself hides every import without a prefix.
      if (_prefix == null && _scope.lookup(name)?.library == _scope.library)
        _scope.library,
      for (final import in _scope._fragment.libraryImports)
        if (import.prefix?.element == _prefix &&
            _lets(import.combinators, name))
          ..._declaring(name, import.importedLibrary, {}),
    };
  }

  Iterable<LibraryElement> _declaring(
    String name,
    LibraryElement? library,
    Set<LibraryElement> visited,
  ) sync* {
    if (library == null || library.isInSdk || !visited.add(library)) return;
    final model = library.getClass(_element.displayName);
    if (model != null && FireAnnotation.model.valueOn(model) != null) {
      yield library;
      return; // It hides what the library exports under the same name.
    }
    for (final fragment in library.fragments) {
      for (final export in fragment.libraryExports) {
        if (!_lets(export.combinators, name)) continue;
        yield* _declaring(name, export.exportedLibrary, visited);
      }
    }
  }
}

bool _lets(List<NamespaceCombinator> combinators, String name) =>
    combinators.every(
      (combinator) => switch (combinator) {
        ShowElementCombinator(:final shownNames) => shownNames.contains(name),
        HideElementCombinator(:final hiddenNames) => !hiddenNames.contains(
          name,
        ),
      },
    );
