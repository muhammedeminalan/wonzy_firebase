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
    final file = options.option('file') ?? '';
    if (file.isEmpty) throw const FormatException('--file is missing.');
    return RulesOptions._(
      file: file,
      renamed: Map.fromEntries(options.multiOption('meta-field').map(_renamed)),
      isCheck: options.flag('check'),
    );
  }

  static MapEntry<MetaField, String> _renamed(String option) {
    final fields = MetaField.values.asNameMap();
    if (option.split('=') case [final field, final name] when name.isNotEmpty) {
      if (fields[field] case final metaField?) return MapEntry(metaField, name);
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
  ..addOption(
    'file',
    valueHelp: 'path',
    help: 'The file with the Security Rules, such as firestore.rules.',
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
