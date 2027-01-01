import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';

/// The name of the class that a factory of [element] redirects to, for every
/// factory that does.
///
/// It is `_Club` for `factory Club(String id) = _Club;`. Another generator may
/// not have written that class yet, so only the source has its name.
Map<ConstructorElement, String> redirectsOf(ClassElement element) {
  final library = element.library;
  final parsed = library.session.getParsedLibraryByElement(library);
  if (parsed is! ParsedLibraryResult) return const {};
  return {
    for (final constructor in element.constructors)
      if (constructor.isFactory)
        if (parsed.getFragmentDeclaration(constructor.firstFragment)?.node
            case ConstructorDeclaration(:final redirectedConstructor?))
          constructor: redirectedConstructor.type.name.lexeme,
  };
}
