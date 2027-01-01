import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_command.dart';

import '../support/rules_app.dart';

const _rules = '// wonzy:begin clubPosts\n// wonzy:end clubPosts\n';

/// Runs the command with [options] in an app with the [code].
Future<(RulesRun, String)> _run(String code, List<String> options) async {
  final app = await createWith(
    _rules,
    models: {
      'lib/fire.dart':
          "import 'package:wonzy_firebase/wonzy_firebase.dart';\n$code",
    },
  );
  final run = await runIn(app, options);
  return (run, rulesOf(app).readAsStringSync());
}

void main() {
  const code = "const a = MetaFields(createdAt: 'created_at', updatedAt: 'u');";
  const created = '--meta-field=createdAt=created_at';
  const updated = '--meta-field=updatedAt=u';

  for (final options in const [
    <String>[],
    ['--check'],
    ['--check', created],
    ['--check', '--meta-field=createdAt=created', updated],
  ]) {
    test('a name that is not passed is an error: $options', () async {
      final (run, rules) = await _run(code, options);

      final missing = [
        if (!options.contains(created))
          '$created for package:app/fire.dart:2:22',
        if (!options.contains(updated))
          '$updated for package:app/fire.dart:2:47',
      ];
      expect(run, (
        exit: RulesExit.failed,
        out: '',
        err:
            'The code gives meta fields a name that the command line does not '
            'have. Pass:\n${missing.join('\n')}\n',
      ));
      expect(rules, _rules);
    });
  }

  test('the names that are passed are in the lists', () async {
    final (run, rules) = await _run(code, const [
      created,
      '--meta-field',
      'updatedAt=u',
    ]);

    expect(run.exit, RulesExit.upToDate);
    expect(run.err, isEmpty);
    expect(rules, contains(r"return ['it\'s.text', 'created_at', 'u'];"));
    expect(run.out, contains("    'created_at',\n    'u',\n    'isDeleted',"));
  });

  test('a name that is no constant has to be passed, with a warning', () async {
    const code = 'MetaFields a(String name) => MetaFields(createdAt: name);';
    final (without, _) = await _run(code, const ['--check']);
    expect(without.exit, RulesExit.failed);
    expect(
      without.err,
      endsWith(
        '\n--meta-field=createdAt=<name> for package:app/fire.dart:2:41\n',
      ),
    );

    final (run, rules) = await _run(code, const [created]);
    expect(run.exit, RulesExit.upToDate);
    expect(
      run.err,
      'Warning: no constant in lib/ confirms '
      '--meta-field=createdAt=created_at.\n',
    );
    expect(rules, contains("'created_at'"));
  });

  test('two configs need a decision, which can be the usual name', () async {
    const code = '''
const a = MetaFields(createdAt: 'a');
const b = MetaFields(createdAt: 'b');
''';
    final (without, _) = await _run(code, const []);
    expect(without.exit, RulesExit.failed);
    expect(without.err, allOf(contains('=a for '), contains('=b for ')));

    for (final (name, isSure) in const [('b', true), ('createdAt', false)]) {
      final (run, rules) = await _run(code, ['--meta-field=createdAt=$name']);
      expect(run.exit, RulesExit.upToDate);
      expect(run.err, isSure ? isEmpty : startsWith('Warning: '));
      expect(rules, contains("'$name'"));
    }
  });

  test('a name that nothing in the package sets is a warning', () async {
    final (run, _) = await _run('const a = MetaFields();', const [created]);

    expect(run.exit, RulesExit.upToDate);
    expect(
      run.err,
      startsWith('Warning: no constant in lib/ confirms $created'),
    );
  });

  test('the usual names in the code need no option', () async {
    final (run, _) = await _run(
      "const a = MetaFields(createdAt: 'createdAt');",
      const [],
    );

    expect(run.exit, RulesExit.upToDate);
    expect(run.err, isEmpty);
  });
}
