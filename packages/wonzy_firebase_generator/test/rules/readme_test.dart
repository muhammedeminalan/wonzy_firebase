import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_command.dart';

import '../support/app_package.dart';
import '../support/readme.dart';
import '../support/rules_app.dart';
import '../support/sources.dart';

/// Checks [rules] with the model of the README.
Future<RulesRun> _check(String rules) async {
  final app = await createApp({
    'lib/user.dart': clubLibrary(readmeModel),
    'firestore.rules': rules,
  });
  return runIn(app, const ['--check']);
}

void main() {
  test('the rules in the README are what the command writes', () async {
    expect(await _check(readmeRules), (
      exit: RulesExit.upToDate,
      out: 'firestore.rules is up to date.\n',
      err: '',
    ));
  });

  test('the difference in the README is what --check prints', () async {
    final run = await _check(readmeRules.replaceFirst("'name'", "'nick'"));

    expect(run.exit, RulesExit.notUpToDate);
    expect(run.out, startsWith(readmeCode('is not up to date.')));
  });
}
