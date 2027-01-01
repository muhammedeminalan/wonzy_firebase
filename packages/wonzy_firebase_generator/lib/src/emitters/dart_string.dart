/// The literal for [text], as the lints of `very_good_analysis` want it.
String dartString(String text) {
  if (!_needsEscapes.hasMatch(text)) {
    final quote = text.contains("'") ? '"' : "'";
    final isRaw = text.contains(r'$') || text.contains(r'\');
    return '${isRaw ? 'r' : ''}$quote$text$quote';
  }
  final escaped = text.replaceAllMapped(
    _special,
    (match) => '\\u{${match[0]!.codeUnitAt(0).toRadixString(16)}}',
  );
  return "'$escaped'";
}

/// No single pair of quotes can contain these.
final _needsEscapes = RegExp('[\\x00-\\x1f\\x7f]|\'.*"|".*\'');
final _special = RegExp(r'''[\x00-\x1f\x7f'"\\$]''');
