/// Whether generated code can use [name] as a public name.
bool isPublicDartName(String name) =>
    _identifier.hasMatch(name) && !_reserved.contains(name);

final _identifier = RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*$');

/// https://dart.dev/language/keywords, the words that are never a name, and
/// the two that are none in an asynchronous function.
const _reserved = {
  'assert', 'await', 'break', 'case', 'catch', 'class', 'const', //
  'continue', 'default', 'do', 'else', 'enum', 'extends', 'false', 'final',
  'finally', 'for', 'if', 'in', 'is', 'new', 'null', 'rethrow', 'return',
  'super', 'switch', 'this', 'throw', 'true', 'try', 'var', 'void', 'while',
  'with', 'yield',
};
