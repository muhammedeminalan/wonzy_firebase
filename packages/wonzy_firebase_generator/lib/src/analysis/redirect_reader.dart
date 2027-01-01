import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';

/// The class that a factory of [element] redirects to, as the source writes it
/// and for every factory that does.
///
/// It is `_Club` for `factory Club(String id) = _Club;`, and also for
/// `= _Club.guest`. Another generator may not have written that class yet, so
/// only the source has its name.
Map<ConstructorElement, String> redirectsOf(ClassElement element) {
  final library = element.library;
  final parsed = library.session.getParsedLibraryByElement(library);
  if (parsed is! ParsedLibraryResult) return const {};
  final prefixes = {
    for (final prefix in library.firstFragment.prefixes) prefix.displayName,
  };
  return {
    for (final constructor in element.constructors)
      if (constructor.isFactory)
        if (parsed.getFragmentDeclaration(constructor.firstFragment)?.node
            case ConstructorDeclaration(:final redirectedConstructor?))
          constructor: _classOf(redirectedConstructor, prefixes),
  };
}

/// The parser takes the first name of `_Club.guest` for an import prefix.
String _classOf(ConstructorName redirected, Set<String> prefixes) {
  final NamedType(:importPrefix, :name) = redirected.type;
  final first = importPrefix?.name.lexeme;
  if (first == null) return name.lexeme;
  return prefixes.contains(first) ? '$first.${name.lexeme}' : first;
}
