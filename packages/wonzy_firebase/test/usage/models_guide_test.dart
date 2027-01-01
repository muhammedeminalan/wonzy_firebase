// The code of doc/models.md, compiled and run.
//
// The code prints and names things that it does not use, as examples do.
// ignore_for_file: avoid_print, unused_result

import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/testing.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import '../codegen/guides/club.dart';
import '../support/snippets.dart';
import 'visit.dart';

final class VisitFields extends TypedFields {
  const VisitFields();

  FieldRef<DateTime> get at => const FieldRef(['at']);
  FieldRef<int> get points => const FieldRef(['points']);
  FieldRef<Sport> get sport =>
      FieldRef(const ['sport'], encode: (sport) => sport.name);
  ListFieldRef<String, List<String>> get tags => ListFieldRef(const ['tags']);
}

void main() {
  late FakeFirestore firestore;
  late WonzyFire fire;

  setUp(() {
    firestore = FakeFirestore();
    fire = WonzyFire(firestore);
  });

  test('every block is in this file or in the model', () {
    expectSnippets(
      'doc/models.md',
      sources: [
        'test/usage/models_guide_test.dart',
        'test/codegen/guides/club.dart',
      ],
    );
  });

  test('a limit of the model stops a write', () async {
    await expectLater(() async {
      final result = await fire.clubs.add(const Club(name: ''));
      if (result case FireFailure(:final error)) {
        // invalidArgument: The field "Club.name" must not be empty.
        print('${error.code.name}: ${error.message}');
      }
    }, prints('invalidArgument: The field "Club.name" must not be empty.\n'));
  });

  test('a document that does not fit says which one it is', () async {
    await firestore.doc('clubs/a').set({'isDeleted': false, 'name': 3});
    final error = (await fire.clubs.getList()).errorOrNull!;
    expect(error.code, FirestoreErrorCode.parse);
    expect(error.path, 'clubs/a');
  });

  test('stores the names of the annotations', () async {
    await fire.clubs.set('a', const Club(name: 'Go', memberCount: 3));
    final club = (await firestore.doc('clubs/a').get()).data()!;
    expect(club, containsPair('member_count', 3));
    expect(club, isNot(contains('id')));

    final posts = fire.clubPosts(clubId: 'a');
    await posts.set('hello', const ClubPost(slug: 'x', title: 'Welcome'));
    final post = (await posts.get('hello')).dataOrNull!;
    expect(post.slug, 'hello');
    expect(
      (await firestore.doc('clubs/a/posts/hello').get()).data(),
      isNot(contains('slug')),
    );
  });

  CollectionRef<Visit> visitsOf(String memberId) {
    final visits = CollectionRef<Visit>(
      fire,
      path: 'members/{memberId}/visits',
      ids: {'memberId': memberId},
      fromDoc: (doc) => Visit(
        id: doc.id,
        place: doc.data['place']! as String,
        at: doc.data['at']! as DateTime,
      ),
      toMap: (visit) => {'place': visit.place, 'at': visit.at},
    );
    return visits;
  }

  test('describes a collection by hand', () async {
    final visits = visitsOf('m1');
    final at = DateTime.utc(2027);
    await visits.set('a', Visit(place: 'Hall', at: at));
    final visit = (await visits.get('a')).dataOrNull!;
    expect((visit.id, visit.place, visit.at), ('a', 'Hall', at));
    expect((await firestore.doc('members/m1/visits/a').get()).exists, isTrue);

    for (final (path, ids) in [
      ('members/m1', <String, String>{}),
      ('members/{memberId}/visits', <String, String>{}),
      ('members/{memberId}/visits', {'memberId': 'a/b'}),
    ]) {
      expect(
        () => CollectionRef<Visit>(
          fire,
          path: path,
          ids: ids,
          fromDoc: Visit.fromDoc,
          toMap: (visit) => visit.toMap(),
        ),
        throwsArgumentError,
        reason: path,
      );
    }
  });

  test('asks for fields by name', () async {
    final visits = CollectionRef<Visit>(
      fire,
      path: 'visits',
      fromDoc: Visit.fromDoc,
      toMap: (visit) => visit.toMap(),
    );
    Future<void> store(String id, Map<String, Object?> data) =>
        firestore.doc('visits/$id').set(data);
    await store('a', {
      'place': 'Hall',
      'at': DateTime.utc(2026),
      'tags': ['new'],
      'points': 2,
      'address': {'city': 'Izmir'},
      'web.site': 'example.com',
    });
    await store('b', {
      'place': 'Hall',
      'at': DateTime.utc(2027),
      'tags': ['new'],
      'points': 3,
    });
    await store('c', {'place': 'Pool', 'at': DateTime.utc(2027)});

    final inHall = visits
        .where((f) => f['place'].isEqualTo('Hall') & f['tags'].contains('new'))
        .orderBy((f) => f['at'].descending());
    final inIzmir = visits.where((f) => f['address.city'].isEqualTo('Izmir'));
    final points = await inHall.sum((f) => f['points'].asNumber);

    Future<List<String>?> ids(FireQuery<Visit, DocFields> query) async =>
        (await query.getList()).dataOrNull?.map((visit) => visit.id).toList();
    expect(await ids(inHall), ['b', 'a']);
    expect(await ids(inIzmir), ['a']);
    expect(points.dataOrNull, 5);

    const site = FieldRef<String>(['web.site']);
    final found = visits.where((_) => site.isEqualTo('example.com'));
    expect(await ids(found), ['a']);
  });

  test('has typed fields without the generator', () async {
    final typed = TypedCollection<Visit, VisitFields>(
      fire,
      path: 'visits',
      fields: const VisitFields(),
      fromDoc: Visit.fromDoc,
      toMap: (visit) => visit.toMap(),
    );
    final busy = typed.where((v) => v.points.isGreaterThan(10));

    await typed.set('a', const Visit(place: 'Hall'));
    await typed.update(
      'a',
      (v) => [
        v.points.set(20),
        v.sport.set(Sport.chess),
        v.tags.arrayUnion(['new']),
        v.at.serverTimestamp(),
      ],
    );
    expect((await busy.count()).dataOrNull, 1);
    final chess = typed.where(
      (v) => v.sport.isEqualTo(Sport.chess) & v.tags.contains('new'),
    );
    expect((await chess.count()).dataOrNull, 1);
  });
}
