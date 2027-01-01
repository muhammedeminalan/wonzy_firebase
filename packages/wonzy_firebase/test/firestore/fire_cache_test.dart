import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

import '../support/club.dart';

void main() {
  late FakeFirebaseFirestore db;
  late WonzyFire fire;
  late DateTime now;

  SoftDeleteCollectionRef<Club> clubsWith(FireCache? cache) =>
      SoftDeleteCollectionRef<Club>(
        fire,
        path: 'clubs',
        fromDoc: Club.fromDoc,
        toMap: (club) => club.toMap(),
        cache: cache,
      );

  /// A change that this package cannot see, like one of another device.
  Future<void> rename(String name) => db.doc('clubs/a').update({'name': name});

  Future<String?> nameFrom(TypedCollection<Club, DocFields> clubs) async =>
      (await clubs.get('a')).dataOrNull?.name;

  setUp(() async {
    db = FakeFirebaseFirestore();
    now = DateTime.utc(2030);
    fire = WonzyFire(db, clock: () => now);
    await clubsWith(null).set('a', const Club(name: 'first'));
  });

  test('without a cache every read asks the database', () async {
    final clubs = clubsWith(null);
    await clubs.get('a');
    await rename('second');

    expect(await nameFrom(clubs), 'second');
  });

  test('a document in memory is used again, unless refresh is true', () async {
    final clubs = clubsWith(const FireCache());
    await clubs.get('a');
    await rename('second');

    expect(await nameFrom(clubs), 'first');
    expect((await clubs.get('a', refresh: true)).dataOrNull?.name, 'second');
    expect(await nameFrom(clubs), 'second');
  });

  test('two collection objects with equal settings share it', () async {
    await clubsWith(const FireCache()).get('a');
    await rename('second');

    expect(await nameFrom(clubsWith(const FireCache())), 'first');
    expect(await nameFrom(clubsWith(const FireCache(maxEntries: 5))), 'second');
  });

  test('it forgets a document after the ttl', () async {
    final clubs = clubsWith(const FireCache(ttl: Duration(minutes: 1)));
    await clubs.get('a');
    await rename('second');

    now = now.add(const Duration(seconds: 59));
    expect(await nameFrom(clubs), 'first');

    now = now.add(const Duration(seconds: 1));
    expect(await nameFrom(clubs), 'second');
  });

  test('it keeps maxEntries documents', () async {
    final clubs = clubsWith(const FireCache(maxEntries: 1));
    await clubs.set('b', const Club(name: 'b'));
    await clubs.get('a');
    await clubs.get('b');
    await rename('second');

    expect(await nameFrom(clubs), 'second');
  });

  final writes =
      <String, Future<Object?> Function(SoftDeleteCollectionRef<Club>)>{
        'set': (clubs) => clubs.set('a', const Club(name: 'new')),
        'update': (clubs) => clubs.update('a', (c) => [c['name'].set('new')]),
        'batch': (clubs) => fire.runBatch(
          (batch) => clubs.inBatch(batch).set('a', const Club(name: 'new')),
        ),
        'transaction': (clubs) => fire.runTransaction((transaction) async {
          clubs.inTransaction(transaction).set('a', const Club(name: 'new'));
        }),
      };
  for (final MapEntry(key: label, value: write) in writes.entries) {
    test('a $label is seen by the next read', () async {
      final clubs = clubsWith(const FireCache());
      await clubs.get('a');

      await write(clubs);

      expect(await nameFrom(clubs), 'new');
    });
  }

  test('a write through another collection object is seen too', () async {
    final clubs = clubsWith(const FireCache());
    await clubs.get('a');

    await clubsWith(null).set('a', const Club(name: 'new'));

    expect(await nameFrom(clubs), 'new');
  });

  test('a document in memory is hidden when it is soft deleted', () async {
    final clubs = clubsWith(const FireCache());
    await clubs.softDelete('a', actorId: 'user');

    expect(await nameFrom(clubs), isNull);
    expect((await clubs.get('a', includeDeleted: true)).dataOrNull?.id, 'a');
    expect(await nameFrom(clubs), isNull);
  });

  test('clearCache forgets everything', () async {
    final clubs = clubsWith(const FireCache());
    await clubs.get('a');
    await rename('second');

    fire.clearCache();

    expect(await nameFrom(clubs), 'second');
  });

  test('settings that cannot work are an ArgumentError', () {
    expect(
      () => clubsWith(const FireCache(ttl: Duration.zero)),
      throwsArgumentError,
    );
    expect(
      () => clubsWith(const FireCache(maxEntries: 0)),
      throwsArgumentError,
    );
  });

  test('settings are equal when their values are', () {
    // Not constant, so that the two are different objects.
    final five = int.parse('5');
    expect(const FireCache(maxEntries: 5), FireCache(maxEntries: five));
    expect(
      const FireCache(maxEntries: 5).hashCode,
      FireCache(maxEntries: five).hashCode,
    );
    expect(const FireCache(), isNot(const FireCache(ttl: Duration(hours: 1))));
  });
}
