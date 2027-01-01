// The first build on a machine summarizes the SDK, and `flutter test` compiles.
@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/field_list.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_command.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_source.dart';

import '../support/recorded_writes.dart';

void main() {
  test('the lists have exactly the fields that the package writes', () async {
    final app = await RecordedApp.record();
    final err = StringBuffer();
    final exit = await runRules(
      const ['--file=firestore.rules'],
      directory: app.directory.path,
      out: StringBuffer(),
      err: err,
    );
    expect(exit, RulesExit.upToDate, reason: '$err');

    final rules = File('${app.directory.path}/firestore.rules');
    final lists = {
      for (final block in RulesSource.parse(rules.readAsBytesSync()).blocks)
        block.name: block.literals.toList(),
    };
    for (final (name, creates, updates) in const [
      ('clubs', ['add', 'set'], ['update', 'softDelete', 'restore']),
      ('clubPosts', ['set a post'], ['update a post']),
      ('log', ['set an entry'], ['update an entry']),
    ]) {
      final writes = {
        for (final write in app.writes)
          write.method: write.fields.map(rulesString),
      };
      for (final method in creates) {
        expect(lists[name], unorderedEquals(writes[method]!), reason: method);
      }
      // These change a part of a document that one of the others created.
      for (final method in updates) {
        expect(lists[name], containsAll(writes[method]!), reason: method);
      }
    }
  });
}
