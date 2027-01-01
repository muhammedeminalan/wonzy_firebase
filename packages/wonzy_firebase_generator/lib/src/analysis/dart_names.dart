import 'package:analyzer/dart/ast/token.dart';

/// Whether generated code can use [name] as a public name.
///
/// The words that are never a name cannot be one, and neither can `await` and
/// `yield`, which are none in an asynchronous function.
bool isPublicDartName(String name) =>
    _identifier.hasMatch(name) &&
    !(Keyword.keywords[name]?.isReservedWord ?? false) &&
    name != 'await' &&
    name != 'yield';

final _identifier = RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*$');
