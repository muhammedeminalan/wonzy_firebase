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
}
