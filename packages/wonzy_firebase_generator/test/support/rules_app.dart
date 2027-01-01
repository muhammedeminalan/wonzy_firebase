import 'dart:io';

import 'package:wonzy_firebase_generator/src/rules/rules_command.dart';

import 'app_package.dart';
import 'sources.dart';

/// What a run of the command left behind.
typedef RulesRun = ({RulesExit exit, String out, String err});

/// Runs the command in [app] for its `firestore.rules`.
Future<RulesRun> runIn(Directory app, [List<String> options = const []]) async {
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

/// The block of the first collection when it is up to date.
const clubsBlock = '''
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

/// The block of the second collection when it is up to date.
const clubPostsBlock = r'''
// wonzy:begin clubPosts
function clubPostsFields() { return ['it\'s.text', 'createdAt', 'updatedAt']; }
// wonzy:end clubPosts
''';

/// An app with two collections, more [models] and a file with [rules].
Future<Directory> createWith(
  String rules, {
  Map<String, String> models = const {},
}) => createApp({..._models, ...models, 'firestore.rules': rules});

/// The file with the rules of [app].
File rulesOf(Directory app) => File('${app.path}/firestore.rules');
