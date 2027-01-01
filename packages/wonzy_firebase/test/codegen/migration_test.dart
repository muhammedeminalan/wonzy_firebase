// The code of the two migration guides, compiled and run.
//
// The code prints, as examples do.
// ignore_for_file: avoid_print, unused_result

import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/testing.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import '../support/snippets.dart';
import 'design/club.dart';
import 'models/post.dart';

const _guides = ['migrate-from-cloud-firestore', 'migrate-from-odm'];
const _sources = [
  'test/codegen/migration_test.dart',
  'test/codegen/design/club.dart',
];

void main() {
  const id = 'a';
  const userId = 'user';
  const club = Club(id: id, name: 'Chess', memberCount: 12);
  late FakeFirestore db;
  late WonzyFire fire;
  late CollectionReference<Map<String, Object?>> old;

  setUp(() {
    db = FakeFirestore();
    fire = WonzyFire(db);
    old = db.collection('clubs');
  });

  /// What an app without this package has stored.
  Future<void> storeOld() => old.doc(id).set({'name': 'Go', 'memberCount': 12});

  Future<void> addFlag() async {
    final plain = CollectionRef<String>(
      fire,
      path: 'clubs',
      fromDoc: (doc) => doc.id,
      toMap: (_) => {},
    );
    final result = await plain.updateAll((f) => [f['isDeleted'].set(false)]);
    expect(result.dataOrNull, isNotNull);
  }

  /// An app has the same lines. Without Firebase they ask for it.
  CollectionReference<Map<String, Object?>> inApp() {
    final db = FirebaseFirestore.instance;
    final old = db.collection('clubs');
    return old;
  }

  test('the old code needs an app', () {
    expect(inApp, throwsA(isA<FirebaseException>()));
  });

  for (final guide in _guides) {
    test('every block of $guide.md is in a test', () {
      expectSnippets('doc/$guide.md', sources: _sources);
    });

    test('every call in the tables of $guide.md is in a test', () {
      final calls = File('doc/$guide.md')
          .readAsLinesSync()
          .where((line) => line.startsWith('|'))
          .expand((line) => RegExp(r'`((fire|old|db)\..*?)`').allMatches(line))
          .map((match) => match[1]!)
          .toList();
      expect(calls, isNotEmpty);
      for (final call in calls) {
        expectCode(call, sources: _sources);
      }
    });
  }

  test('old documents are found after the field was added', () async {
    await storeOld();
    final clubs = fire.clubs.orderBy((c) => c.name.ascending());
    expect((await fire.clubs.get(id)).dataOrNull, isNotNull);
    expect((await clubs.getList()).dataOrNull, isEmpty);

    await addFlag();

    expect((await clubs.getList()).dataOrNull?.single.memberCount, 12);
  });

  test('adding the field again brings deleted documents back', () async {
    await storeOld();
    await addFlag();
    await fire.clubs.softDelete(id, actorId: userId);
    await addFlag();
    expect((await fire.clubs.get(id)).dataOrNull, isNotNull);
  });

  Future<Map<String, Object?>?> stored() async =>
      (await old.doc(id).get()).data();

  test('the old calls of the table', () async {
    const map = {'name': 'Chess', 'memberCount': 12};
    await old.doc(id).set(map);
    await old.add(map);
    await old.doc(id).update({'name': 'Go'});
    await old.doc(id).update({'memberCount': FieldValue.increment(1)});
    expect(await stored(), {'name': 'Go', 'memberCount': 13});

    final big = await old.where('memberCount', isGreaterThan: 10).get();
    final live = await old.orderBy('name').snapshots().first;
    final last = live.docs.first;
    final next = await old
        .orderBy('name')
        .startAfterDocument(last)
        .limit(20)
        .get();
    expect((big.size, live.size, next.size), (2, 2, 1));
    expect((await old.count().get()).count, 2);
    expect((await old.doc(id).snapshots().first).exists, isTrue);
    final read = await db.runTransaction((t) => t.get(old.doc(id)));
    expect(read.data()?['name'], 'Go');

    final batch = db.batch()..update(old.doc(id), {'name': 'Chess'});
    await batch.commit();
    await old.doc(id).delete();
    expect(await stored(), isNull);
  });

  test('the new calls of the tables', () async {
    await fire.clubs.set(id, club);
    await fire.clubs.update(id, (c) => [c.name.set('Go')]);
    await fire.clubs.update(id, (c) => [c.memberCount.increment(1)]);
    expect(await stored(), containsPair('name', 'Go'));
    expect(await stored(), containsPair('memberCount', 13));
    await fire.runBatch(
      (batch) => batch.nativeBatch.set(fire.clubs.nativeReference.doc(id), {
        'memberCount': FieldValue.increment(1),
      }, SetOptions(merge: true)),
    );
    expect(await stored(), containsPair('memberCount', 14));

    await fire.clubs.add(club);
    final big = await fire.clubs
        .where((c) => c.memberCount.isGreaterThan(10))
        .getList();
    final live = await fire.clubs
        .orderBy((c) => c.name.ascending())
        .watchList()
        .first;
    final down = await fire.clubs.orderBy((c) => c.name.descending()).getList();
    expect(big.dataOrNull, hasLength(2));
    expect(live.dataOrNull?.map((c) => c.name), ['Chess', 'Go']);
    expect(down.dataOrNull?.map((c) => c.name), ['Go', 'Chess']);
    expect((await fire.clubs.watch(id).first).dataOrNull?.name, 'Go');
    expect((await fire.clubs.count()).dataOrNull, 2);

    final first = await fire.clubs
        .orderBy((c) => c.name.ascending())
        .getPage(limit: 1);
    final page = first.dataOrNull!;
    final next = await fire.clubs
        .orderBy((c) => c.name.ascending())
        .getPage(limit: 20, after: page.next);
    expect(next.dataOrNull?.items, hasLength(1));

    final read = await fire.runTransaction(
      (t) => fire.clubs.inTransaction(t).get(id),
    );
    expect(read.dataOrNull?.name, 'Go');

    await fire.clubs.softDelete(id, actorId: userId);
    expect(await stored(), containsPair('isDeleted', true));
    await fire.runBatch((batch) => fire.clubs.inBatch(batch).hardDelete(id));
    expect(await stored(), isNull);
    await fire.clubs.hardDelete(id);

    expect(fire.clubs.nativeReference.path, 'clubs');
    expect(fire.clubs.nativeQuery, isA<Query<Map<String, Object?>>>());
  });

  test('a collection below a document', () async {
    await old.doc('$id/posts/p').set({'title': 'Hello'});
    final posts = await fire
        .posts(clubId: id)
        .orderBy((post) => post.title.ascending())
        .getList();
    expect(posts.dataOrNull?.single.title, 'Hello');
  });

  test('a failure is a result', () async {
    await fire.clubs.set(id, club);
    await expectLater(() async {
      switch (await fire.clubs.get(id)) {
        case FireSuccess(data: final club?):
          print(club.name);
        case FireSuccess():
          print('There is no such club.');
        case FireFailure(:final error):
          print('That did not work: ${error.code.name}');
      }
    }, prints('Chess\n'));
  });

  testWidgets('a widget shows a query', (tester) async {
    await fire.clubs.set(id, club);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FireBuilder(
          query: fire.clubs.orderBy((c) => c.name.ascending()),
          builder: (context, clubs) => switch (clubs) {
            null => const Text('Loading'),
            FireSuccess(:final data) => Text('${data.length} clubs'),
            FireFailure(:final error) => Text(error.code.name),
          },
        ),
      ),
    );
    expect(find.text('Loading'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('1 clubs'), findsOneWidget);
  });
}
