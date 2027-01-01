// The rules and the writes come from `build`, `flutter test` and the analyzer.
@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_command.dart';

import '../support/firestore_emulator.dart';
import '../support/recorded_writes.dart';

/// Names that are close to one in the list, and one that is nothing like them.
const _extraFields = {
  'clubs': [
    'role',
    'id', // The id of the document is no field of it.
    'local', // Has @FireField(ignore: true).
    'memberCount', // The name in Dart. It is stored as `member_count`.
    'web', // The first part of `web.site`, which is one name.
    'city', // A field of the map `home`.
  ],
  // The collection has no soft delete.
  'posts': ['role', 'deletedAt', 'deletedBy'],
};

const _skip =
    'Needs the Firestore emulator. Run in packages/wonzy_firebase_generator:\n'
    'firebase emulators:exec --config test/emulator/firebase.json '
    '--project demo-wonzy-rules --only firestore "dart test test/emulator"';

void main() {
  final host = FirestoreEmulator.runningHost;

  group('with the generated lists, the Security Rules', () {
    late FirestoreEmulator emulator;
    late List<RecordedWrite> writes;
    late String rules;

    setUpAll(() async {
      emulator = FirestoreEmulator(host!);
      final app = await RecordedApp.record();
      writes = app.writes;
      final err = StringBuffer();
      final exit = await runRules(
        const ['--file=firestore.rules'],
        directory: app.directory.path,
        out: StringBuffer(),
        err: err,
      );
      expect(exit, RulesExit.upToDate, reason: '$err');
      rules = File('${app.directory.path}/firestore.rules').readAsStringSync();
    });

    tearDownAll(() => emulator.close());

    setUp(() async {
      await emulator.clear();
      await emulator.useRules(rules);
    });

    Future<int> send(RecordedWrite write, {String? extra}) => emulator.commit(
      write.toRest(emulator.nameOf(write.path), extra: extra),
    );

    RecordedWrite writeOf(String method) =>
        writes.singleWhere((write) => write.method == method);

    test('accept every write of the package', () async {
      for (final write in writes) {
        expect(await send(write), 200, reason: write.method);
      }

      final club = await emulator.fieldsOf('clubs/a');
      expect(club['name'], {'stringValue': 'Go'});
      expect(club['isDeleted'], {'booleanValue': false});
      expect(club['deletedBy'], {'nullValue': null});
      final post = await emulator.fieldsOf('clubs/a/posts/p');
      expect(post['text'], {'stringValue': 'Bye'});
    });

    test('reject every write with one more field', () async {
      for (final write in writes) {
        final collection = write.path.split('/').reversed.elementAt(1);
        for (final extra in _extraFields[collection]!) {
          final status = await send(write, extra: extra);
          expect(status, 403, reason: '${write.method} with $extra');
        }
        // The next one may change what this one creates.
        expect(await send(write), 200, reason: write.method);
      }
    });

    test('can check only what an update changes, as in the README', () async {
      final update = writeOf('update');
      Map<String, Object?> rankOf(int value) => {
        'update': {
          'name': emulator.nameOf('clubs/a'),
          'fields': {
            'rank': {'integerValue': '$value'},
          },
        },
        'updateMask': {
          'fieldPaths': ['rank'],
        },
      };
      await send(writeOf('set'));
      // Like a Cloud Function, or an old version of the model.
      expect(await emulator.commit(rankOf(1), asOwner: true), 200);
      expect(await send(update), 403, reason: 'the document has the field');

      await emulator.useRules(
        rules.replaceAll(
          'request.resource.data.keys()',
          'request.resource.data.diff(resource.data).affectedKeys()',
        ),
      );
      expect(await send(update), 200);
      expect(await send(update, extra: 'role'), 403);
      expect(await emulator.commit(rankOf(2)), 403);
    });
  }, skip: host == null ? _skip : false);
}
