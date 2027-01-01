import 'dart:convert';
import 'dart:typed_data';

/// The content of a file with Security Rules, and the blocks in it that belong
/// to this package.
///
/// A block is what stands between two markers, each on a line of its own:
///
/// ```text
/// // wonzy:begin clubs
/// // wonzy:end clubs
/// ```
final class RulesSource {
  RulesSource._(this._text, this.blocks);

  /// Finds the blocks in [bytes].
  ///
  /// Throws a [FormatException] that names the line when it is not clear where
  /// a block starts or ends, or when a block contains something that
  /// [replace] must not delete.
  factory RulesSource.parse(List<int> bytes) {
    // Every byte becomes one character. What is no UTF-8, a byte order mark and
    // every line break are then the same when they are written again.
    final text = latin1.decode(bytes);
    return RulesSource._(text, _BlockReader(text).read());
  }

  final String _text;

  /// The blocks, in the order of the file. No two have the same name.
  final List<RulesBlock> blocks;

  /// The bytes of the file with the function in [functions] as the content of
  /// its block.
  ///
  /// Everything else stays as it is, also the markers.
  Uint8List replace(Map<RulesBlock, List<String>> functions) {
    final output = StringBuffer();
    var written = 0;
    for (final block in blocks) {
      final function = functions[block];
      if (function == null) continue;
      output
        ..write(_text.substring(written, block._start))
        ..write(latin1.decode(utf8.encode(block._contentFor(function))));
      written = block._end;
    }
    output.write(_text.substring(written));
    return latin1.encode(output.toString());
  }
}

/// What stands between two markers.
final class RulesBlock {
  RulesBlock._(
    this.name, {
    required this.line,
    required String content,
    required String indent,
    required String newline,
    required int start,
    required int end,
  }) : _content = content,
       _indent = indent,
       _newline = newline,
       _start = start,
       _end = end;

  /// The name in both markers.
  final String name;

  /// The line of the first marker, counted from 1.
  final int line;

  final String _content;

  /// The white space in front of the first marker.
  final String _indent;

  /// The line break after the first marker.
  final String _newline;

  /// The place of the content in the file.
  final int _start;
  final int _end;

  /// The string literals in the block, as they are written there.
  Iterable<String> get literals => literalsIn(_content);

  /// Whether the block contains exactly the lines of [function].
  bool contains(List<String> function) => _content == _contentFor(function);

  String _contentFor(List<String> function) =>
      [for (final line in function) '$_indent$line$_newline'].join();
}

/// The string literals in [code], as they are written there.
Iterable<String> literalsIn(String code) =>
    RegExp(_string).allMatches(code).map((match) => match[0]!);

final class _BlockReader {
  _BlockReader(this._text);

  final String _text;
  final _blocks = <RulesBlock>[];
  _Marker? _open;

  List<RulesBlock> read() {
    for (final match in _token.allMatches(_text)) {
      final token = match[0]!;
      if (token.startsWith(RegExp('[\'"]'))) continue;
      final marker = _markerPattern.firstMatch(token.trimRight());
      if (marker != null) {
        _add(_Marker(_text, match.start, marker));
      } else if (_nearMiss.firstMatch(token) case final nearMiss?) {
        _reject(match.start + nearMiss.start);
      }
    }
    if (_open case final open?) {
      throw FormatException(
        'Line ${open.line}: the block `${open.name}` has no end. '
        'Add `// wonzy:end ${open.name}` after it.',
      );
    }
    return List.unmodifiable(_blocks);
  }

  /// To ignore the text at [offset] could mean to ignore a whole block.
  Never _reject(int offset) {
    final line = _lineAt(_text, offset);
    final text = _decode(_text.split('\n')[line - 1]).trim();
    throw FormatException(
      'Line $line: this looks like a marker, but is none: `$text`. A marker is '
      'exactly `// wonzy:begin clubs` or `// wonzy:end clubs`, on a line of its '
      'own and not in another comment.',
    );
  }

  void _add(_Marker marker) {
    final _Marker(:line, :name) = marker..check();
    final open = _open;
    if (open == null && !marker.isBegin) {
      throw FormatException(
        'Line $line: the block `$name` ends, but it has no begin.',
      );
    }
    if (open == null) {
      for (final block in _blocks) {
        if (block.name != name) continue;
        throw FormatException(
          'Line $line: the block `$name` exists in line ${block.line} already. '
          'Keep one, in a place where all your rules can call its function.',
        );
      }
      _open = marker;
    } else if (marker.isBegin || name != open.name) {
      throw FormatException(
        'Line $line: the block `${open.name}` of line ${open.line} has no end '
        'before this marker of `$name`.',
      );
    } else {
      _blocks.add(_block(open, marker));
      _open = null;
    }
  }

  RulesBlock _block(_Marker begin, _Marker end) {
    final content = _decode(_text.substring(begin.lineEnd, end.lineStart));
    if (!_ownContent(begin.name).hasMatch(content)) {
      throw FormatException(
        'Line ${begin.line}: the block `${begin.name}` contains something '
        'other than `${begin.name}Fields()` with a list of names. Move it out '
        'of the block: everything in there is replaced.',
      );
    }
    return RulesBlock._(
      begin.name,
      line: begin.line,
      content: content,
      indent: _text.substring(begin.lineStart, begin.start),
      newline: _text.startsWith('\r', begin.lineEnd - 2) ? '\r\n' : '\n',
      start: begin.lineEnd,
      end: end.lineStart,
    );
  }
}

/// A comment such as `// wonzy:begin clubs`.
final class _Marker {
  _Marker(this._text, this.start, RegExpMatch match)
    : isBegin = match[1] == 'begin',
      name = match[2]!.trim();

  final String _text;
  final bool isBegin;
  final String name;

  /// Where the comment starts.
  final int start;

  late final int lineStart = switch (_text.lastIndexOf('\n', start)) {
    -1 => _text.startsWith(_byteOrderMark) ? _byteOrderMark.length : 0,
    final lineBreak => lineBreak + 1,
  };

  /// Behind the line break. Only the last line has none, and nothing follows
  /// it.
  late final int lineEnd = _text.indexOf('\n', start) + 1;

  late final int line = _lineAt(_text, start);

  void check() {
    if (_text.substring(lineStart, start).trim().isNotEmpty) {
      throw FormatException('Line $line: a marker needs a line of its own.');
    }
    if (!_name.hasMatch(name)) {
      throw FormatException(
        'Line $line: a marker needs the name of one collection, such as '
        '`// wonzy:begin clubs`.',
      );
    }
  }
}

const _string = r'''(?:'(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*")''';

/// The one of UTF-8, with a character for every byte.
const _byteOrderMark = '\xef\xbb\xbf';

/// The characters in [bytes], which has one character for every byte.
String _decode(String bytes) =>
    utf8.decode(latin1.encode(bytes), allowMalformed: true);

int _lineAt(String text, int offset) =>
    '\n'.allMatches(text.substring(0, offset)).length + 1;

/// A string, a comment, or other text that could be meant as a marker.
final _token = RegExp(
  '$_string|//[^\\n]*|/\\*[^]*?(?:\\*/|\$)|${_nearMiss.pattern}',
  caseSensitive: false,
);
final _markerPattern = RegExp(r'^//\s*wonzy:(begin|end)\b(.*)$');

/// Text that is probably meant as a marker, such as in `/// wonzy:begin clubs`.
/// A note such as `wonzy: check this` is not.
final _nearMiss = RegExp(
  r'\bwonzy(?:[ \t:_-]+(?:begin|end|start|stop)|:\S)',
  caseSensitive: false,
);
final _name = RegExp(r'^\w+$');

/// What this package writes into the block [name], however it is formatted, or
/// nothing.
RegExp _ownContent(String name) => RegExp(
  '^\\s*(?:function\\s+${name}Fields'
  r'\s*\(\s*\)\s*\{\s*return\s*\['
  '\\s*(?:$_string\\s*(?:,\\s*)?)*'
  r'\]\s*;?\s*\}\s*)?$',
);
