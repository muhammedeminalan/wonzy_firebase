import 'dart:io';

import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_command.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_options.dart';
import 'package:wonzy_firebase_generator/src/rules/written_fields.dart';

void main() {
  test('reads the file and the names', () {
    final options = RulesOptions.parse(const [
      '--file',
      'firebase/firestore.rules',
      '--meta-field=createdAt=created_at,updatedAt=updated_at',
      '--meta-field=isDeleted=deleted',
    ])!;

    expect(options.file, 'firebase/firestore.rules');
    expect(options.isCheck, isFalse);
    expect(options.renamed, {
      MetaField.createdAt: 'created_at',
      MetaField.updatedAt: 'updated_at',
      MetaField.isDeleted: 'deleted',
    });
  });

  Future<(RulesExit, String, String)> run(List<String> arguments) async {
    final out = StringBuffer();
    final err = StringBuffer();
    final exit = await runRules(
      arguments,
      directory: Directory.current.path,
      out: out,
      err: err,
    );
    return (exit, '$out', '$err');
  }

  test('shows the help', () async {
    expect(await run(const ['--help']), (RulesExit.upToDate, rulesUsage, ''));
    expect(rulesUsage, contains('--file=<path>'));
  });

  const names = 'createdAt, updatedAt, isDeleted, deletedAt, deletedBy';
  String notRenamed(String option) =>
      '"$option" does not rename a meta field. Write for example '
      '--meta-field=createdAt=created_at, with one of $names.';
  for (final MapEntry(key: arguments, value: message) in {
    <String>[]: '--file is missing.',
    ['--file=']: '--file is missing.',
    ['firestore.rules']: '"firestore.rules" is no option.',
    ['--files=a']: 'Could not find an option named "--files".',
    for (final option in [
      'created=a',
      'createdAt',
      'createdAt=',
      'createdAt=a=b',
    ])
      ['--file=a', '--meta-field=$option']: notRenamed(option),
  }.entries) {
    test('${arguments.join(' ')} is a wrong command line', () async {
      expect(await run(arguments), (
        RulesExit.usage,
        '',
        '$message\n\n$rulesUsage',
      ));
    });
  }

  test('every end has its own exit code', () {
    expect(RulesExit.values.map((exit) => exit.code), [0, 1, 64, 65]);
  });
}
