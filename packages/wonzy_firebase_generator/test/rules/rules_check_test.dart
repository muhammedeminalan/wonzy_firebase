import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_command.dart';

import '../support/rules_app.dart';

/// Runs `--check` on [rules] and expects that the file stays as it is.
Future<RulesRun> _check(String rules) async {
  final app = await createWith(rules);
  final file = rulesOf(app);
  final long = DateTime(2000);
  file.setLastModifiedSync(long);

  final run = await runIn(app, const ['--check']);
  expect(file.lastModifiedSync(), long);
  expect(file.readAsStringSync(), rules);
  return run;
}

void main() {
  test('blocks that are up to date', () async {
    expect(await _check('$clubsBlock$clubPostsBlock'), (
      exit: RulesExit.upToDate,
      out: 'firestore.rules is up to date.\n',
      err: '',
    ));
  });

  test('shows the names that were added and removed', () async {
    const rules = '''
// wonzy:begin clubPosts
// wonzy:end clubPosts
match /clubs/{club} {
  // wonzy:begin clubs
  function clubsFields() {
    return ['rank', 'createdAt', 'updatedAt', 'größe', 'isDeleted', "name"];
  }
  // wonzy:end clubs
}
''';
    expect(await _check(rules), (
      exit: RulesExit.notUpToDate,
      out: r'''
firestore.rules is not up to date.

Line 1, block `clubPosts`:
  + 'it\'s.text'
  + 'createdAt'
  + 'updatedAt'

Line 4, block `clubs`:
  - 'rank'
  - 'größe'
  - "name"
  + 'name'
  + 'deletedAt'
  + 'deletedBy'

Run the command without --check to write it.
''',
      err: '',
    ));
  });

  test('the same names in another form are a difference too', () async {
    final onOneLine = clubsBlock.replaceAll(RegExp(r"(?<=[',\[])\n *"), ' ');
    expect(onOneLine, isNot(clubsBlock));

    expect(await _check('$onOneLine$clubPostsBlock'), (
      exit: RulesExit.notUpToDate,
      out: '''
firestore.rules is not up to date.

Line 1, block `clubs`:
  The names are the same, but not how they are written.

Run the command without --check to write it.
''',
      err: '',
    ));
  });

  test('a collection without a block is a note and no failure', () async {
    expect(await _check(clubsBlock), (
      exit: RulesExit.upToDate,
      out: '''
firestore.rules is up to date.

firestore.rules has no block for clubPosts.
''',
      err: '',
    ));
  });

  test('a file without any block fails and shows what to paste', () async {
    final run = await _check('// the fields of clubs\n');

    expect(run.exit, RulesExit.notUpToDate);
    expect(run.out, contains(clubsBlock));
  });

  test('a mistake is no drift', () async {
    final run = await _check('// wonzy:begin clubs\n');

    expect(run.exit, RulesExit.failed);
    expect(run.err, startsWith('firestore.rules has a mistake.\nLine 1: '));
  });
}
