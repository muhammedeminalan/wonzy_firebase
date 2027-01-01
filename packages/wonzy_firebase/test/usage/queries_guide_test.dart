// The code of doc/queries.md, compiled and run.
//
// The code prints and names things that it does not use, as examples do.
// ignore_for_file: avoid_print, unused_result

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/testing.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import '../codegen/guides/club.dart';
import '../support/snippets.dart';

const _clubs = {
  'a': Club(
    name: 'Izmir Chess',
    memberCount: 120,
    rating: 4,
    tags: ['youth'],
    address: Address(city: 'Izmir'),
  ),
  'go': Club(name: 'Go', memberCount: 20, tags: ['official', 'beginners']),
  'swim': Club(
    name: 'Swimmers',
    sport: Sport.swimming,
    memberCount: 200,
    rating: 2,
  ),
};

void main() {
  const clubId = 'a';
  late FakeFirestore firestore;
  late WonzyFire fire;

  setUp(() async {
    firestore = FakeFirestore();
    fire = WonzyFire(
      firestore,
      config: const FireConfig(retry: RetryPolicy.none),
    );
    for (final MapEntry(:key, :value) in _clubs.entries) {
      await fire.clubs.set(key, value);
    }
  });

  Future<List<String>?> ids(FireQuery<Club, ClubFields> query) async =>
      (await query.getList()).dataOrNull?.map((club) => club.id).toList();

  final shown = <List<String>>[];
  void show(List<Club> clubs) =>
      shown.add([for (final club in clubs) club.name]);
  setUp(shown.clear);

  test('every block is in this file', () {
    expectSnippets(
      'doc/queries.md',
      sources: ['test/usage/queries_guide_test.dart'],
    );
  });

  test('reads one document', () async {
    await expectLater(() async {
      switch (await fire.clubs.get(clubId)) {
        case FireSuccess(data: final club?):
          print(club.name);
        case FireSuccess():
          print('There is no such club.');
        case FireFailure(:final error):
          print('That did not work: ${error.code.name}');
      }
    }, prints('Izmir Chess\n'));
    expect((await fire.clubs.get('nobody')).isSuccess, isTrue);

    await firestore.disableNetwork();
    final unknown = await fire.clubs.get('never read');
    expect(unknown.errorOrNull?.code, FirestoreErrorCode.unavailable);
  });

  test('watches one document', () async {
    await expectLater(() async {
      final subscription = fire.clubs.watch(clubId).listen((result) {
        print(result.dataOrNull?.memberCount);
      });
      await pumpEventQueue();
      await subscription.cancel();
    }, prints('120\n'));
  });

  test('has every filter of the table', () async {
    final found = <String, FireFilter Function(ClubFields)>{
      'a go': (c) => c.sport.isEqualTo(Sport.chess),
      'swim': (c) => c.sport.isNotEqualTo(Sport.chess),
      ' go ': (c) => c.memberCount.isLessThan(21),
      'go': (c) => c.memberCount.isLessThanOrEqualTo(20),
      'a swim': (c) => c.memberCount.isGreaterThan(20),
      'go a swim': (c) => c.memberCount.isGreaterThanOrEqualTo(20),
      'a go ': (c) => c.sport.isIn([Sport.chess, Sport.football]),
      'swim ': (c) => c.sport.isNotIn([Sport.chess]),
      'a': (c) => c.tags.contains('youth'),
      'a  go': (c) => c.tags.containsAny(['youth', 'beginners']),
      ' go': (c) => c.rating.isEqualTo(null),
    };
    for (final MapEntry(key: text, value: filter) in found.entries) {
      final expected = text.split(' ').where((id) => id.isNotEmpty);
      expect(
        await ids(fire.clubs.where(filter)),
        unorderedEquals(expected),
        reason: text,
      );
    }
  });

  test('filters by a map and by the id', () async {
    final big = fire.clubs.where((c) => c.memberCount.isGreaterThan(100));
    expect(await ids(big), ['a', 'swim']);

    final inIzmir = fire.clubs.where((c) => c.address.city.isEqualTo('Izmir'));
    final some = fire.clubs.where((c) => c.documentId.isIn([clubId, 'go']));
    expect(await ids(inIzmir), ['a']);
    expect(await ids(some), ['a', 'go']);
  });

  test('joins filters', () async {
    final popular = fire.clubs.where(
      (c) =>
          c.sport.isEqualTo(Sport.chess) &
          (c.memberCount.isGreaterThan(100) | c.tags.contains('official')),
    );
    expect(await ids(popular), ['go', 'a']);
  });

  test('sorts and limits', () async {
    final sorted = fire.clubs
        .orderBy((c) => c.memberCount.descending())
        .orderBy((c) => c.name.ascending());
    await fire.clubs.set('b', const Club(name: 'Bridge', memberCount: 200));
    expect(await ids(sorted), ['b', 'swim', 'a', 'go']);
    await fire.clubs.hardDelete('b');

    final withIz = fire.clubs.orderBy(
      (c) => c.name.ascending(startAt: 'Iz', endAt: 'Iz\uf8ff'),
    );
    expect(await ids(withIz), ['a']);

    final top = fire.clubs.orderBy((c) => c.rating.descending()).limit(3);
    final last = fire.clubs.orderBy((c) => c.name.ascending()).limitToLast(3);
    expect(await ids(top), ['a', 'swim', 'go']);
    expect(await ids(last), ['go', 'a', 'swim']);

    final between = fire.clubs.orderBy(
      (c) => c.memberCount.descending(startAfter: 200, endBefore: 20),
    );
    expect(await ids(between), ['a']);
  });

  test('reads a list', () async {
    final big = fire.clubs.where((c) => c.memberCount.isGreaterThan(100));
    await expectLater(() async {
      final result = await big.getList();
      for (final club in result.dataOrNull ?? const <Club>[]) {
        print('${club.name}: ${club.memberCount}');
      }
    }, prints('Izmir Chess: 120\nSwimmers: 200\n'));
  });

  test('reads page by page', () async {
    for (var i = 10; i < 30; i++) {
      await fire.clubs.set('$i', Club(name: 'Club $i'));
    }
    final byName = fire.clubs.orderBy((c) => c.name.ascending());

    PageCursor? next;
    do {
      final page = await byName.getPage(limit: 20, after: next);
      if (page case FireSuccess(:final data)) show(data.items);
      next = page.dataOrNull?.next;
    } while (next != null);

    expect(shown.map((names) => names.length), [20, 3]);
    final wrong = await byName.limit(3).getPage();
    expect(wrong.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
  });

  test('listens to a list', () async {
    final big = fire.clubs.where((c) => c.memberCount.isGreaterThan(100));
    final subscription = big.watchList().listen((result) {
      switch (result) {
        case FireSuccess(:final data):
          show(data);
        case FireFailure(:final error):
          print(error.code.name);
      }
    });
    await pumpEventQueue();
    expect(shown.last, ['Izmir Chess', 'Swimmers']);

    await fire.clubs.update('a', (c) => [c.memberCount.set(1)]);
    await pumpEventQueue();
    expect(shown.last, ['Swimmers']);
    await subscription.cancel();
  });

  testWidgets('builds a widget', (tester) async {
    final list = FireBuilder(
      query: fire.clubs.orderBy((c) => c.name.ascending()).limit(20),
      builder: (context, result) => switch (result) {
        null => const Text('Loading'),
        FireSuccess(data: []) => const Text('No clubs yet.'),
        FireSuccess(:final data) => Column(
          children: [for (final club in data) Text(club.name)],
        ),
        FireFailure(:final error) => Text(error.code.name),
      },
    );
    await tester.pumpWidget(
      Directionality(textDirection: TextDirection.ltr, child: list),
    );
    expect(find.text('Loading'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Swimmers'), findsOneWidget);
  });

  test('has a list that grows', () async {
    for (var i = 10; i < 30; i++) {
      await fire.clubs.set('$i', Club(name: 'Club $i'));
    }
    final byName = fire.clubs.orderBy((c) => c.name.ascending());
    expect(byName.watchPages().loadMore, throwsStateError);
    await expectLater(() async {
      final pages = byName.watchPages(pageSize: 20);
      final subscription = pages.stream.listen((result) {
        if (result case FireSuccess(:final data)) {
          show(data.items);
          if (!data.hasMore) print('That is all.');
        }
      });

      final longer = await pages.loadMore();
      if (longer case FireFailure(:final error)) print(error.code.name);
      await subscription.cancel();
    }, prints(matches(r'^(That is all\.\n)+$')));
    expect(shown.first, hasLength(20));
    expect(shown.last, hasLength(23));
  });

  test('counts and adds up', () async {
    final big = fire.clubs.where((c) => c.memberCount.isGreaterThan(100));
    await expectLater(() async {
      final count = await big.count();
      final members = await big.sum((c) => c.memberCount);
      final rating = await big.average((c) => c.rating);
      print('${count.dataOrNull} clubs, ${members.dataOrNull} members');
      expect(rating.dataOrNull, 3);
    }, prints('2 clubs, 320.0 members\n'));
    final none = fire.clubs.where((c) => c.name.isEqualTo('Go'));
    expect(
      await none.average((c) => c.rating),
      const FireSuccess<double?, FirestoreError>(null),
    );
  });

  test('finds the posts of all clubs', () async {
    for (final clubId in ['a', 'go']) {
      await fire
          .clubPosts(clubId: clubId)
          .set('p', const ClubPost(slug: 'p', title: 'News'));
    }
    final news = await fire
        .clubPosts(clubId: 'any')
        .collectionGroup()
        .where((p) => p.title.isEqualTo('News'))
        .getList();
    expect(news.dataOrNull, hasLength(2));
  });

  test('asks the server or the cache', () async {
    final big = fire.clubs.where((c) => c.memberCount.isGreaterThan(100));
    final fresh = await fire.clubs.get(clubId, policy: ReadPolicy.serverOnly);
    final quick = await big.getList(policy: ReadPolicy.cacheFirst);
    expect(fresh.dataOrNull?.name, 'Izmir Chess');
    expect(quick.dataOrNull, hasLength(2));
  });

  test('a query that cannot work fails with invalidArgument', () async {
    FireQuery<Club, ClubFields> empty() =>
        fire.clubs.where((c) => c.sport.isIn([]));
    expect(
      (await empty().getList()).errorOrNull?.code,
      FirestoreErrorCode.invalidArgument,
    );
    expect(
      (await fire.clubs.limit(0).getList()).errorOrNull?.code,
      FirestoreErrorCode.invalidArgument,
    );
  });
}
