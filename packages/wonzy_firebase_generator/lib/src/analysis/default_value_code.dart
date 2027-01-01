import 'package:analyzer/dart/analysis/features.dart';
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
  required FeatureSet features,
}) {
  const start = 'final _ = ';
  final unit = parseString(
    content: '$start$code;',
    featureSet: features,
    throwIfDiagnostics: false,
  ).unit;
  final output = StringBuffer();
  var written = start.length;
  final brackets = <TokenType>[];
  for (
    Token? token = unit.beginToken;
    token != null && !token.isEof;
    token = token.next
  ) {
    if (_opening.contains(token.type)) brackets.add(token.type);
    if (_closing.contains(token.type)) brackets.removeLast();
    if (!staticNames.contains(token.lexeme)) continue;
    if (_isMemberOrLabel(token, brackets)) continue;
    final name = '$className.${token.lexeme}';
    final isInterpolated =
        token.previous?.type == TokenType.STRING_INTERPOLATION_IDENTIFIER;
    output
      ..write('$start$code'.substring(written, token.offset))
      ..write(isInterpolated ? '{$name}' : name);
    written = token.end;
  }
  output.write('$start$code'.substring(written));
  return output.toString();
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
