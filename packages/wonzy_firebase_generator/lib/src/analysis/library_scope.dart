import 'package:analyzer/dart/element/element.dart';

/// What the generated part of [library] can name.
///
/// A part has no imports of its own, so it sees what its library imports.
final class LibraryScope {
  /// Looks up names in [library].
  const LibraryScope(this.library);

  /// The library that the generated code becomes a part of.
  final LibraryElement library;

  LibraryFragment get _fragment => library.firstFragment;

  /// The element that [name] stands for without a prefix.
  Element? lookup(String name) => _fragment.scope.lookup(name).getter;

  /// How the library writes [element], such as `Color` or `ui.Color`.
  ///
  /// `null` when the library does not import it.
  String? codeFor(Element element) {
    final name = element.name;
    if (name == null) return null;
    if (lookup(name) == element) return name;
    for (final prefix in _fragment.prefixes) {
      if (prefix.scope.lookup(name).getter == element) {
        return '${prefix.name}.$name';
      }
    }
    return null;
  }

  /// Whether the library can use [name], which is generated next to
  /// [element] and does not exist yet.
  ///
  /// It cannot when every import of [element] filters names with `show`.
  bool seesNextTo(Element element, String name) {
    if (element.library == library) return true;
    return _fragment.libraryImports.any((import) {
      bool lets(String? name) => import.combinators.every(
        (combinator) => switch (combinator) {
          ShowElementCombinator(:final shownNames) => shownNames.contains(name),
          HideElementCombinator(:final hiddenNames) => !hiddenNames.contains(
            name,
          ),
        },
      );
      final exported = import.importedLibrary?.exportNamespace;
      return exported?.get2(element.name ?? '') == element &&
          lets(element.name) &&
          lets(name);
    });
  }
}
