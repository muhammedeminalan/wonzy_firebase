// The rules and the writes come from `build`, `flutter test` and the analyzer.
@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_command.dart';

import '../support/firestore_emulator.dart';
import '../support/readme.dart';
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
  'log': ['updatedAt', 'isDeleted'],
};

const _skip =
    'Needs the Firestore emulator. Run in packages/wonzy_firebase_generator:\n'
    'firebase emulators:exec --config test/emulator/firebase.json '
    '--project demo-wonzy-rules --only firestore "dart test test/emulator"';

void main() {
  final host = FirestoreEmulator.runningHost;

  final skip = host == null ? _skip : false;

  group('with the generated lists, the Security Rules', skip: skip, () {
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

    setUp(() => emulator.clear());

    Future<int> send(RecordedWrite write, {String? user, String? extra}) =>
        emulator.commit(
          write.toRest(emulator.nameOf(write.path), extra: extra),
          user: user,
        );

    group('of a test', () {
      late final clubWrites = writes.where(
        (write) => write.path.startsWith('clubs/'),
      );

      setUp(() => emulator.useRules(rules));

      test('accept every write of the package', () async {
        for (final write in clubWrites) {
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
        for (final write in clubWrites) {
          final collection = write.path.split('/').reversed.elementAt(1);
          for (final extra in _extraFields[collection]!) {
            final status = await send(write, extra: extra);
            expect(status, 403, reason: '${write.method} with $extra');
          }
          // The next one may change what this one creates.
          expect(await send(write), 200, reason: write.method);
        }
      });
    });

    group('of the README', () {
      // `toRest` sets them to true. The last one is in no list.
      const protected = ['role', 'isDeleted', 'deletedAt', 'deletedBy', 'rank'];

      RecordedWrite writeOf(String method) =>
          writes.singleWhere((write) => write.method == method);

      setUp(() => emulator.useRules(readmeRules));

      test('let users create, change and replace their document', () async {
        for (final method in ['set a user', 'rename a user', 'set a user']) {
          expect(await send(writeOf(method), user: 'ada'), 200, reason: method);
        }
      });

      test('reject every other user', () async {
        for (final method in ['set a user', 'rename a user']) {
          final write = writeOf(method);
          expect(await send(write), 403, reason: '$method, signed out');
          expect(await send(write, user: 'bob'), 403, reason: method);
          expect(await send(write, user: 'ada'), 200, reason: method);
        }
      });

      test('reject a protected and an unknown field', () async {
        for (final method in ['set a user', 'rename a user', 'set a user']) {
          final write = writeOf(method);
          for (final extra in protected) {
            final status = await send(write, user: 'ada', extra: extra);
            expect(status, 403, reason: '$method with $extra');
          }
          expect(await send(write, user: 'ada'), 200, reason: method);
        }
        for (final method in ['promote a user', 'softDelete a user']) {
          expect(await send(writeOf(method), user: 'ada'), 403, reason: method);
        }
      });

      test('accept a document with a field of a server', () async {
        final rename = writeOf('rename a user');
        await send(writeOf('set a user'), user: 'ada');
        await emulator.commitAsServer(
          rename.toRest(emulator.nameOf(rename.path), extra: 'rank'),
        );

        expect(await send(rename, user: 'ada'), 200);
        final user = await emulator.fieldsOf(rename.path);
        expect(user['rank'], {'booleanValue': true});
        final replace = writeOf('set a user');
        expect(await send(replace, user: 'ada'), 403, reason: 'deletes rank');
      });
    });
  });
}
