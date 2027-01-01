// What was written shows in the next read.
// ignore_for_file: unused_result

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import 'models/club.dart';
import 'models/club_post.dart';

Club _club(String name, {int members = 0}) => Club(
  id: 'ignored',
  name: name,
  memberCount: members,
  createdAt: DateTime.utc(1999),
  updatedAt: DateTime.utc(1999),
);

void main() {
  late FakeFirebaseFirestore db;
  late WonzyFire fire;

  setUp(() {
    db = FakeFirebaseFirestore();
    fire = WonzyFire(db);
  });

  Future<Map<String, Object?>?> stored(String path) async =>
      (await db.doc(path).get()).data();

  test('the fields of the package are read and never written', () async {
    await fire.clubs.set('a', _club('Chess'));

    final club = (await fire.clubs.get('a')).dataOrNull!;
    expect(club.id, 'a');
    expect(club.createdAt!.year, greaterThan(1999));
    expect(club.createdAt!.isUtc, isTrue);
    expect(club.updatedAt!.year, greaterThan(1999));
    final data = (await stored('clubs/a'))!;
    expect(data, containsPair('isDeleted', false));
    expect(data, containsPair('deletedBy', null));
    expect(data, isNot(contains('id')));
  });

  test('without soft delete, isDeleted is a field like any other', () async {
    const post = ClubPost(slug: '', text: 'a', isDeleted: true);

    await fire.clubPosts(clubId: 'a').set('p', post);

    final data = await stored('clubs/a/posts/p');
    expect(data, containsPair('isDeleted', true));
    expect(data, isNot(contains('deletedAt')));
    expect(data, isNot(contains('slug')));
  });

  test('a soft deleted document is hidden and can come back', () async {
    await fire.clubs.set('a', _club('Chess'));

    await fire.clubs.softDelete('a', actorId: 'ada');
    expect((await fire.clubs.get('a')).dataOrNull, isNull);
    expect((await fire.clubs.getList()).dataOrNull, isEmpty);
    final trash = await fire.clubs
        .onlyDeleted()
        .where((c) => c.name.isEqualTo('Chess'))
        .getList();
    expect(trash.dataOrNull!.single.id, 'a');

    await fire.clubs.restore('a');
    expect((await fire.clubs.get('a')).dataOrNull!.name, 'Chess');
  });

  test('pages follow each other', () async {
    for (final (index, name) in ['a', 'b', 'c'].indexed) {
      await fire.clubs.set(name, _club(name, members: index));
    }
    final query = fire.clubs.orderBy((c) => c.memberCount.descending());

    final first = (await query.getPage(limit: 2)).dataOrNull!;
    final last = (await query.getPage(limit: 2, after: first.next)).dataOrNull!;

    expect(first.items.map((club) => club.name), ['c', 'b']);
    expect(last.items.map((club) => club.name), ['a']);
    expect(last.next, isNull);
  });

  test('a subcollection belongs to one document', () async {
    await fire
        .clubPosts(clubId: 'a')
        .set('p', const ClubPost(slug: '', text: 'x', sport: Sport.rowing));

    final posts = await fire
        .clubPosts(clubId: 'a')
        .where((p) => p.sport.isEqualTo(Sport.rowing))
        .getList();
    expect(posts.dataOrNull!.single.slug, 'p');
    expect((await fire.clubPosts(clubId: 'b').getList()).dataOrNull, isEmpty);
    for (final id in ['', 'a/posts/p', '..']) {
      expect(() => fire.clubPosts(clubId: id), throwsArgumentError);
    }
  });

  test('a batch writes to several collections', () async {
    await fire.clubs.set('a', _club('Chess'));
    await fire.clubs.set('b', _club('Rowing'));

    final result = await fire.runBatch((batch) {
      fire.clubs.inBatch(batch)
        ..update('a', (c) => [c.sport.set(Sport.rowing)])
        ..softDelete('b', actorId: 'ada');
      fire
          .clubPosts(clubId: 'a')
          .inBatch(batch)
          .set('p', const ClubPost(slug: '', text: 'x'));
    });

    expect(result.isSuccess, isTrue);
    expect((await fire.clubs.get('a')).dataOrNull!.sport, Sport.rowing);
    expect((await fire.clubs.get('b')).dataOrNull, isNull);
    final post = await fire.clubPosts(clubId: 'a').get('p');
    expect(post.dataOrNull!.text, 'x');
  });

  test('a transaction reads models and changes fields', () async {
    await fire.clubs.set('a', _club('Chess', members: 4));

    final result = await fire.runTransaction((transaction) async {
      final clubs = fire.clubs.inTransaction(transaction);
      final club = await clubs.get('a');
      clubs.update('a', (c) => [c.memberCount.set(club!.memberCount + 1)]);
      return club!.name;
    });

    expect(result.dataOrNull, 'Chess');
    expect((await fire.clubs.get('a')).dataOrNull!.memberCount, 5);
  });

  test('a collection with a cache reads a document once', () async {
    final clubs = ClubCollection(fire, cache: const FireCache());
    await fire.clubs.set('a', _club('Chess'));

    await clubs.get('a');
    await db.doc('clubs/a').update({'name': 'Rowing'});

    expect((await clubs.get('a')).dataOrNull!.name, 'Chess');
    expect((await fire.clubs.get('a')).dataOrNull!.name, 'Rowing');
  });
}
