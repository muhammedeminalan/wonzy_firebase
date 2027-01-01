// What was written shows in the next read.
// ignore_for_file: unused_result

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

void main() {
  late FakeFirebaseFirestore db;
  late List<FireCall> calls;
  late WonzyFire fire;

  SoftDeleteCollectionRef<String> posts(String club, {FireCache? cache}) =>
      SoftDeleteCollectionRef(
        fire,
        path: 'clubs/{clubId}/posts',
        ids: {'clubId': club},
        fromDoc: (doc) => doc.path,
        toMap: (_) => {},
        cache: cache,
      );

  setUp(() async {
    db = FakeFirebaseFirestore();
    calls = [];
    fire = WonzyFire(db, config: FireConfig(observer: calls.add));
    for (final path in ['clubs/a/posts/1', 'clubs/b/posts/2', 'posts/3']) {
      await db.doc(path).set({'likes': 1, 'isDeleted': false});
    }
    await db.doc('clubs/b/posts/gone').set({'likes': 1, 'isDeleted': true});
    await db.doc('clubs/b/members/4').set({'likes': 1, 'isDeleted': false});
  });

  test('has the documents of every collection with the name', () async {
    final found = await posts('any').collectionGroup().getList();

    expect(
      found.dataOrNull,
      unorderedEquals(['clubs/a/posts/1', 'clubs/b/posts/2', 'posts/3']),
    );
    expect(calls.single.path, 'posts');
  });

  test('without soft delete it has all of them', () async {
    final group = CollectionRef<String>(
      fire,
      path: 'posts',
      fromDoc: (doc) => doc.path,
      toMap: (_) => {},
    ).collectionGroup();

    expect((await group.getList()).dataOrNull, hasLength(4));
  });

  test('can be written to where its documents are', () async {
    final group = posts('any').collectionGroup();
    final updated = await group.updateAll((f) => [f['likes'].increment(1)]);
    expect(updated.dataOrNull!.count, 3);
    expect((await db.doc('clubs/a/posts/1').get()).data()!['likes'], 2);

    final deleted = await group.softDeleteAll(actorId: 'me');
    expect(deleted.dataOrNull!.count, 3);
    expect((await group.getList()).dataOrNull, isEmpty);
    expect(
      (await db.doc('clubs/b/members/4').get()).data()!['isDeleted'],
      isFalse,
    );
  });

  test('a write to it reaches the memory of each collection', () async {
    final cached = posts('a', cache: const FireCache());
    await cached.get('1');
    await posts('any').collectionGroup().hardDeleteAll();

    expect((await cached.get('1')).dataOrNull, isNull);
  });

  test('is not the query of one collection', () {
    final root = CollectionRef<String>(
      fire,
      path: 'posts',
      fromDoc: (doc) => doc.path,
      toMap: (_) => {},
    ).limit(1);
    final group = CollectionRef<String>(
      fire,
      path: 'posts',
      fromDoc: (doc) => doc.path,
      toMap: (_) => {},
    ).collectionGroup().limit(1);

    expect(group, isNot(root));
    expect(posts('a').collectionGroup(), posts('b').collectionGroup());
  });

  test('two databases have nothing in common', () async {
    final other = WonzyFire(FakeFirebaseFirestore());
    final here = posts('a', cache: const FireCache());
    final there = SoftDeleteCollectionRef<String>(
      other,
      path: 'clubs/a/posts',
      fromDoc: (doc) => doc.path,
      toMap: (_) => {},
      cache: const FireCache(),
    );

    expect((await here.get('1')).dataOrNull, isNotNull);
    expect((await there.get('1')).dataOrNull, isNull);
  });
}
