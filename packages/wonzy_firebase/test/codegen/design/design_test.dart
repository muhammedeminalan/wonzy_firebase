// The examples print what came out.
// ignore_for_file: avoid_print

import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import 'club.dart';

/// The code blocks of the section about the generator in `docs/design.md`.
List<String> _blocks() {
  final design = File('../../docs/design.md').readAsStringSync();
  final section = design.split('\n## 5. Generator\n').last.split('\n## ').first;
  return [
    for (final match in RegExp(
      r'```dart\n(.*?)```',
      dotAll: true,
    ).allMatches(section))
      match[1]!,
  ];
}

void main() {
  test('the design is used word for word', () {
    final [model, use, ...] = _blocks();
    final test = File('test/codegen/design/design_test.dart').readAsLinesSync();

    expect(File('test/codegen/design/club.dart').readAsStringSync(), model);
    expect(
      test.map((line) => line.trim()).join('\n'),
      contains(use.trim().split('\n').map((line) => line.trim()).join('\n')),
    );
  });

  test('the documents of the generator show the same code', () {
    final [model, use, ...] = _blocks();

    for (final name in ['README.md', 'example/README.md']) {
      final text = File('../wonzy_firebase_generator/$name').readAsStringSync();
      expect(text, allOf(contains(model), contains(use)), reason: name);
    }
  });

  test('the code of the design works', () async {
    final db = FakeFirebaseFirestore();
    final fire = WonzyFire(db);
    const uid = 'ada';
    final added = await fire.clubs.add(
      const Club(id: '', name: 'Chess', memberCount: 1),
    );
    final id = added.dataOrNull!.id;

    final page = await fire.clubs
        .where((c) => c.name.isEqualTo('Chess'))
        .orderBy((c) => c.memberCount.descending())
        .getPage(limit: 20);

    final updated = await fire.clubs.update(
      id,
      (c) => [c.memberCount.increment(1)],
    );
    if (updated.isSuccess) print('One more member.');

    final deleted = await fire.clubs.softDelete(id, actorId: uid);
    if (deleted.isSuccess) print('Deleted. restore() brings it back.');

    final club = page.dataOrNull!.items.single;
    expect((club.id, club.name, club.memberCount), (id, 'Chess', 1));
    expect((await fire.clubs.get(id)).dataOrNull, isNull);
    final data = (await db.doc('clubs/$id').get()).data();
    expect(data, containsPair('memberCount', 2));
    expect(data, containsPair('deletedBy', uid));
  });
}
