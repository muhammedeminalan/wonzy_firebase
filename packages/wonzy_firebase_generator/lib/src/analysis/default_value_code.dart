import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/token.dart';

/// Makes the default value [code] of a constructor work outside of its class.
///
/// The code may use a static member of the class without naming the class:
/// `this.level = defaultLevel` becomes `Club.defaultLevel`.
String defaultValueCode(
  String code, {
  required String className,
  required Set<String> staticNames,
}) {
  final output = StringBuffer();
  var written = 0;
  final brackets = <TokenType>[];
  for (final (token, offset) in _tokensOf(code)) {
    if (_opening.contains(token.type)) brackets.add(token.type);
    if (_closing.contains(token.type)) brackets.removeLast();
    if (!staticNames.contains(token.lexeme)) continue;
    if (_isMemberOrLabel(token, brackets)) continue;
    final name = '$className.${token.lexeme}';
    final isInterpolated =
        token.previous?.type == TokenType.STRING_INTERPOLATION_IDENTIFIER;
    output
      ..write(code.substring(written, offset))
      ..write(isInterpolated ? '{$name}' : name);
    written = offset + token.length;
  }
  output.write(code.substring(written));
  return output.toString();
}

/// Makes [code], an argument of an annotation, a constant in other places.
///
/// Nothing in an annotation needs the word `const`: `@Default([])` becomes
/// `const []`.
String constantCode(String code) {
  final output = StringBuffer();
  var written = 0;
  // Where the current operand starts, or `null` when it is a constant already.
  int? start;
  // For every open bracket, whether it only groups: `(a ?? [])`.
  final groups = <bool>[];
  for (final (token, offset) in _tokensOf(code)) {
    if (_closing.contains(token.type)) groups.removeLast();
    var isGroup = false;
    if (!groups.contains(false)) {
      if (offset == 0 || _beforeOperand.contains(token.previous?.type)) {
        start = token.type == Keyword.CONST ? null : offset;
      }
      isGroup = offset == start && token.type == TokenType.OPEN_PAREN;
      if (start != null && !isGroup && _creating.contains(token.type)) {
        output.write('${code.substring(written, start)}const ');
        written = start;
        start = null;
      }
    }
    if (_opening.contains(token.type)) groups.add(isGroup);
  }
  output.write(code.substring(written));
  return output.toString();
}

/// The tokens of the expression [code], with their place in it.
Iterable<(Token, int)> _tokensOf(String code) sync* {
  const start = 'final _ = ';
  final unit = parseString(
    content: '$start$code;',
    throwIfDiagnostics: false,
  ).unit;
  for (
    Token? token = unit.beginToken;
    token != null && !token.isEof;
    token = token.next
  ) {
    final offset = token.offset - start.length;
    if (offset >= 0 && offset < code.length) yield (token, offset);
  }
}

/// Whether [token] names a member of something else, or a named argument.
bool _isMemberOrLabel(Token token, List<TokenType> brackets) {
  final previous = token.previous?.type;
  if (previous == TokenType.PERIOD) return true;
  return token.next?.type == TokenType.COLON &&
      brackets.lastOrNull == TokenType.OPEN_PAREN &&
      (previous == TokenType.OPEN_PAREN || previous == TokenType.COMMA);
}

const Set<TokenType> _opening = {
  TokenType.OPEN_PAREN,
  TokenType.OPEN_CURLY_BRACKET,
  TokenType.OPEN_SQUARE_BRACKET,
  TokenType.STRING_INTERPOLATION_EXPRESSION,
};
const Set<TokenType> _closing = {
  TokenType.CLOSE_PAREN,
  TokenType.CLOSE_CURLY_BRACKET,
  TokenType.CLOSE_SQUARE_BRACKET,
};

/// Brackets of a list, a map, a set or the call of a constructor.
const Set<TokenType> _creating = {
  TokenType.OPEN_PAREN,
  TokenType.OPEN_CURLY_BRACKET,
  TokenType.OPEN_SQUARE_BRACKET,
  TokenType.INDEX,
};

/// What stands in front of a value that can be the whole result.
const Set<TokenType> _beforeOperand = {
  TokenType.OPEN_PAREN,
  TokenType.QUESTION,
  TokenType.QUESTION_QUESTION,
  TokenType.COLON,
};
