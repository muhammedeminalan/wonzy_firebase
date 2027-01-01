/// The function that returns the names of [fields], for Security Rules.
///
/// It stands on one line when it fits, like in the design, and has one line
/// for each name otherwise, so that a diff shows which one changed.
List<String> fieldListFunction(String block, List<String> fields) {
  final names = fields.map(rulesString).toList();
  final line = 'function ${block}Fields() { return [${names.join(', ')}]; }';
  if (line.length <= _maxLength) return [line];
  return [
    'function ${block}Fields() {',
    '  return [',
    for (final (index, name) in names.indexed)
      '    $name${index == names.length - 1 ? '' : ','}',
    '  ];',
    '}',
  ];
}

const _maxLength = 80;

/// The string literal for [text] in Security Rules.
///
/// A literal cannot contain a line break, and a backslash starts an escape
/// there. A dollar sign means nothing.
String rulesString(String text) {
  final escaped = text.replaceAllMapped(_special, (match) {
    final character = match[0]!;
    if (character == "'" || character == r'\') return '\\$character';
    final code = character.codeUnitAt(0).toRadixString(16).padLeft(4, '0');
    return '\\u$code';
  });
  return "'$escaped'";
}

final _special = RegExp(r"[\x00-\x1f\x7f'\\]");
