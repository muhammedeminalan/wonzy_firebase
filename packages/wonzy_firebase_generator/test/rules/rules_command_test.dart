import 'dart:io';

import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_command.dart';

import '../support/app_package.dart';
import '../support/sources.dart';

/// What a run of the command left behind.
typedef _Run = ({RulesExit exit, String out, String err});

Future<_Run> _run(Directory app, [List<String> options = const []]) async {
  final out = StringBuffer();
  final err = StringBuffer();
  final exit = await runRules(
    ['--file=firestore.rules', ...options],
    directory: app.path,
    out: out,
    err: err,
  );
  return (exit: exit, out: '$out', err: '$err');
}

final Map<String, String> _models = {
  'lib/club.dart': clubLibrary('''
@FireCollection('clubs', softDelete: true)
class Club {
  const Club(this.name);
  final String name;
}

@FireCollection('clubs/{clubId}/posts', accessor: 'clubPosts')
class Post {
  const Post(this.text);
  @FireField(name: "it's.text")
  final String text;
}
'''),
};

/// The same accessor in another library.
final Map<String, String> _events = {
  'lib/event.dart': clubLibrary('''
@FireCollection('events/{eventId}/posts', accessor: 'clubPosts')
class EventPost {
  const EventPost(this.text);
  final String text;
}
'''),
};

const _clubs = '''
// wonzy:begin clubs
function clubsFields() {
  return [
    'name',
    'createdAt',
    'updatedAt',
    'isDeleted',
    'deletedAt',
    'deletedBy'
  ];
}
// wonzy:end clubs
''';

const _clubPosts = r'''
// wonzy:begin clubPosts
function clubPostsFields() { return ['it\'s.text', 'createdAt', 'updatedAt']; }
// wonzy:end clubPosts
''';

void main() {
  Future<Directory> createWith(
    String rules, {
    Map<String, String> models = const {},
  }) => createApp({..._models, ...models, 'firestore.rules': rules});

  File rulesOf(Directory app) => File('${app.path}/firestore.rules');

  test('writes every block, and nothing the second time', () async {
    final app = await createWith('''
// wonzy:begin clubPosts
// wonzy:end clubPosts
match /clubs/{club} {
  // wonzy:begin clubs
  function clubsFields() { return ['old']; }
  // wonzy:end clubs
}''');
    final indented = _clubs.trim().split('\n').join('\n  ');
    final expected = '${_clubPosts}match /clubs/{club} {\n  $indented\n}';

    expect(await _run(app), (
      exit: RulesExit.upToDate,
      out: 'Updated in firestore.rules: clubPosts, clubs.\n',
      err: '',
    ));
    expect(rulesOf(app).readAsStringSync(), expected);

    // The file is not written again, which would wake up an emulator.
    final long = DateTime(2000);
    rulesOf(app).setLastModifiedSync(long);
    expect(await _run(app), (
      exit: RulesExit.upToDate,
      out: 'firestore.rules is up to date.\n',
      err: '',
    ));
    expect(rulesOf(app).lastModifiedSync(), long);
    expect(rulesOf(app).readAsStringSync(), expected);
  });

  test('a collection without a block is shown with what to paste', () async {
    final app = await createWith(_clubs);

    expect(await _run(app), (
      exit: RulesExit.upToDate,
      out:
          '''
firestore.rules is up to date.

firestore.rules has no block for clubPosts.
Paste what you need into `match /databases/{database}/documents`:

$_clubPosts
Then add it to the conditions for create and update, such as:

&& request.resource.data.keys().hasOnly(clubPostsFields())
''',
      err: '',
    ));
  });

  test('a file without any block is not up to date', () async {
    const rules = "rules_version = '2';\r\n";
    final app = await createWith(rules);

    final run = await _run(app);
    expect(run.exit, RulesExit.notUpToDate);
    expect(
      run.out,
      allOf(
        startsWith('\nfirestore.rules has no block for clubs, clubPosts.\n'),
        contains('\n$_clubs\n$_clubPosts\n'),
      ),
    );
    expect(rulesOf(app).readAsStringSync(), rules);
  });

  test('the printed blocks are up to date after they were pasted', () async {
    final app = await createWith('');
    rulesOf(app).writeAsStringSync((await _run(app)).out);

    expect((await _run(app)).out, 'firestore.rules is up to date.\n');
  });

  test('names that MetaFields change have to be passed', () async {
    final app = await createWith(
      '// wonzy:begin clubPosts\n// wonzy:end clubPosts\n',
      models: {
        'lib/fire.dart': "const a = MetaFields(createdAt: 'created_at');",
      },
    );

    final without = await _run(app);
    expect(without.exit, RulesExit.upToDate);
    expect(
      without.err,
      'package:app/fire.dart creates MetaFields. Pass every name that it '
      'changes, such as --meta-field=createdAt=created_at.\n',
    );

    final run = await _run(app, const [
      '--meta-field=createdAt=created_at',
      '--meta-field',
      'deletedBy=deleted_by',
    ]);
    expect(run.err, isEmpty);
    expect(
      rulesOf(app).readAsStringSync(),
      contains(r"return ['it\'s.text', 'created_at', 'updatedAt'];"),
    );
    expect(run.out, contains("    'deletedAt',\n    'deleted_by'\n"));
  });

  test('a change that was saved during the analysis is kept', () async {
    final app = await createWith(_clubs);
    final run = _run(app);
    rulesOf(
      app,
    ).writeAsStringSync('// saved\n${_clubs.replaceAll('name', '')}');
    await run;

    expect(rulesOf(app).readAsStringSync(), '// saved\n$_clubs');
  });

  group('changes nothing', () {
    Future<void> expectFailure(
      String rules,
      Object message, {
      Map<String, String> models = const {},
    }) async {
      // The first block could be written, the mistake comes after it.
      final text = '// wonzy:begin clubs\n// wonzy:end clubs\n$rules';
      final app = await createWith(text, models: models);

      final run = await _run(app);
      expect(run.exit, RulesExit.failed);
      expect(run.out, isEmpty);
      expect(run.err, message);
      expect(rulesOf(app).readAsStringSync(), text);
    }

    test('when a block has the name of no collection', () async {
      await expectFailure(
        '// wonzy:begin club\n// wonzy:end club\n',
        'firestore.rules is not changed.\n'
            'Line 3: no collection has the accessor `club`. Remove the '
            'block, or write another name in both markers: clubs, clubPosts.\n',
      );
    });

    test('when a marker is missing', () async {
      await expectFailure(
        '// wonzy:begin clubPosts\n',
        'firestore.rules is not changed.\n'
            'Line 3: the block `clubPosts` has no end. Add '
            '`// wonzy:end clubPosts` after it.\n',
      );
    });

    test('when a block could belong to two collections', () async {
      await expectFailure(
        '// wonzy:begin clubPosts\n// wonzy:end clubPosts\n',
        'firestore.rules is not changed.\n'
            'Line 3: the accessor `clubPosts` belongs to Post '
            '(package:app/club.dart) and to EventPost (package:app/event.dart). '
            'Set another `accessor:` in all but one of them.\n',
        models: _events,
      );
    });

    test('when a model cannot be generated', () async {
      await expectFailure(
        '',
        startsWith('Member.rules has the unsupported type `RegExp`.\n'),
        models: {
          'lib/member.dart': clubLibrary('''
@FireCollection('members')
class Member {
  const Member(this.rules);
  final RegExp rules;
}
'''),
        },
      );
    });
  });

  test('a file that cannot be read or written', () async {
    final app = await createWith(_clubs);
    rulesOf(app).renameSync('${app.path}/other.rules');
    expect(await _run(app), (
      exit: RulesExit.failed,
      out: '',
      err: 'Cannot read firestore.rules: No such file or directory.\n',
    ));

    const text = '// wonzy:begin clubs\n// wonzy:end clubs\n';
    rulesOf(app).writeAsStringSync(text);
    Process.runSync('chmod', ['a-w', rulesOf(app).path]);
    expect(await _run(app), (
      exit: RulesExit.failed,
      out: '',
      err: 'Cannot write firestore.rules: Permission denied.\n',
    ));
    expect(rulesOf(app).readAsStringSync(), text);
  }, testOn: '!windows');

  test('works in a directory of the package, and only in a package', () async {
    final app = await createWith(_clubs);
    final firebase = Directory('${app.path}/firebase')..createSync();
    rulesOf(app).renameSync('${firebase.path}/firestore.rules');

    expect((await _run(firebase)).exit, RulesExit.upToDate);
    File('${app.path}/pubspec.yaml').deleteSync();
    expect(
      (await _run(firebase)).err,
      '${firebase.path} is not in a package: there is no pubspec.yaml.\n',
    );
  });

  test('a package without collections', () async {
    final app = await createApp({'firestore.rules': _clubs});

    expect(await _run(app), (
      exit: RulesExit.failed,
      out: '',
      err:
          'There is no class with @FireCollection in ${app.path}/lib.\n'
          'Run the command in the package that has your models.\n',
    ));
  });

  test('two collections with one accessor do not stop the others', () async {
    final app = await createWith(_clubs, models: _events);

    final run = await _run(app);
    expect(run.exit, RulesExit.upToDate);
    expect(
      run.out,
      'firestore.rules is up to date.\n\n'
      'No block is possible: the accessor `clubPosts` belongs to Post '
      '(package:app/club.dart) and to EventPost (package:app/event.dart). '
      'Set another `accessor:` in all but one of them.\n',
    );
  });
}
