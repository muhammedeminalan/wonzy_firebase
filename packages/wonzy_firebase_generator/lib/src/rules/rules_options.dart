import 'package:args/args.dart';
import 'package:wonzy_firebase_generator/src/rules/written_fields.dart';

/// What the command line of the `rules` command says.
final class RulesOptions {
  RulesOptions._({
    required this.file,
    required this.renamed,
    required this.isCheck,
  });

  /// The path of the file with the Security Rules.
  final String file;

  /// The meta fields with a name of the user.
  final Map<MetaField, String> renamed;

  /// Whether to report what is out of date instead of writing it.
  final bool isCheck;

  /// Reads [arguments]. Returns `null` when they ask for help.
  ///
  /// Throws a [FormatException] when something is missing or unknown.
  static RulesOptions? parse(List<String> arguments) {
    final options = _parser.parse(arguments);
    if (options.flag('help')) return null;
    if (options.rest case [final argument, ...]) {
      throw FormatException('"$argument" is no option.');
    }
    return RulesOptions._(
      file: _fileIn(options.multiOption('file')),
      renamed: _renamedIn(options.multiOption('meta-field')),
      isCheck: options.flag('check'),
    );
  }

  static String _fileIn(List<String> files) => switch (files) {
    [] || [''] => throw const FormatException('--file is missing.'),
    [final file] => file,
    _ => throw const FormatException(
      '--file is there more than once. Run the command for each file.',
    ),
  };

  static Map<MetaField, String> _renamedIn(List<String> options) {
    final renamed = <MetaField, String>{};
    for (final option in options) {
      final (field, name) = _parse(option);
      if (renamed.containsKey(field)) {
        throw FormatException('--meta-field renames ${field.name} twice.');
      }
      renamed[field] = name;
    }
    // `MetaFields` rejects this too, but only when the app runs.
    final owners = <String, MetaField>{};
    for (final field in MetaField.values) {
      final name = renamed[field] ?? field.name;
      final owner = owners[name];
      if (owner != null) {
        throw FormatException(
          '--meta-field gives ${owner.name} and ${field.name} the same name '
          '"$name".',
        );
      }
      owners[name] = field;
    }
    return renamed;
  }

  static (MetaField, String) _parse(String option) {
    final fields = MetaField.values.asNameMap();
    if (option.split('=') case [final field, final name] when name.isNotEmpty) {
      if (fields[field] case final metaField?) return (metaField, name);
    }
    throw FormatException(
      '"$option" does not rename a meta field. Write for example '
      '--meta-field=createdAt=created_at, with one of '
      '${fields.keys.join(', ')}.',
    );
  }
}

/// Explains the command line.
final String rulesUsage =
    '''
Writes the fields of your collections into the marked blocks of a file with
Security Rules.

Usage: dart run wonzy_firebase_generator:rules --file=<path>

${_parser.usage}
''';

final _parser = ArgParser()
  // Only one is allowed. An option that is not multiple ignores the others.
  ..addMultiOption(
    'file',
    valueHelp: 'path',
    help: 'The file with the Security Rules, such as firestore.rules.',
    splitCommas: false,
  )
  ..addFlag(
    'check',
    negatable: false,
    help: 'Change nothing, and exit with 1 when a block is not up to date.',
  )
  ..addMultiOption(
    'meta-field',
    valueHelp: 'createdAt=created_at',
    help: 'A name that the MetaFields of your FireConfig change.',
  )
  ..addFlag('help', abbr: 'h', negatable: false, help: 'Show this text.');
