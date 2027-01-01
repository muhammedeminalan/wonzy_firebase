// The code of doc/setup.md, compiled and run. What needs a Firebase app or the
// SDK itself is only compiled.
//
// The code prints and names things that it does not use, as examples do.
// ignore_for_file: avoid_print, unused_local_variable, unused_result

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/testing.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import '../codegen/guides/club.dart';
import '../support/snippets.dart';
import 'visit.dart';

void logSlowCalls(FireCall call) {
  if (call.duration < const Duration(seconds: 1)) return;
  final place = call.path ?? 'several collections';
  print('${call.operation.name} $place: ${call.duration.inMilliseconds} ms');
}

void useEmulator(WonzyFire fire) {
  fire.nativeFirestore.useFirestoreEmulator('localhost', 8080);
}

void keepData(WonzyFire fire) {
  fire.nativeFirestore.settings = const Settings(persistenceEnabled: true);
}

void main() {
  const clubId = 'a';
  late FakeFirestore firestore;
  late WonzyFire fire;

  setUp(() {
    firestore = FakeFirestore();
    fire = WonzyFire(firestore);
  });

  Future<Map<String, Object?>> stored(String path) async =>
      (await firestore.doc(path).get()).data()!;

  test('every block is in this file', () {
    expectSnippets(
      'doc/setup.md',
      sources: ['test/usage/setup_guide_test.dart'],
    );
  });

  test('the code that needs an app gets as far as asking for it', () {
    final asksForAnApp = throwsA(isA<FirebaseException>());
    expect(() {
      final fire = WonzyFire(FirebaseFirestore.instance);
      return fire;
    }, asksForAnApp);
    expect(() {
      final archive = WonzyFire(
        FirebaseFirestore.instanceFor(
          app: Firebase.app(),
          databaseId: 'archive',
        ),
      );
      return archive;
    }, asksForAnApp);
  });

  test('takes every setting', () async {
    final reported = <FirestoreError>[];
    void report(FirestoreError error, StackTrace? stackTrace) =>
        reported.add(error);

    final fire = WonzyFire(
      firestore,
      config: FireConfig(
        metaFields: const MetaFields(createdAt: 'created_at'),
        readTimeout: const Duration(seconds: 8),
        writeTimeout: const Duration(seconds: 3),
        retry: const RetryPolicy(maxAttempts: 2),
        pageSize: 50,
        pageProbe: PageProbe.optimistic,
        onUnexpectedError: (error) => report(error, error.stackTrace),
        observer: logSlowCalls,
      ),
    );

    await fire.clubs.set(clubId, const Club(name: 'Go'));
    expect(await stored('clubs/$clubId'), contains('created_at'));
    await fire.clubs.add(const Club(name: ''));
    expect(reported.single.code, FirestoreErrorCode.invalidArgument);
  });

  test('has the defaults of the tables', () {
    const config = FireConfig();
    expect(config.readTimeout, const Duration(seconds: 10));
    expect(config.writeTimeout, const Duration(seconds: 5));
    expect(config.pageSize, 20);
    expect(config.pageProbe, PageProbe.lookahead);
    expect(config.retry.maxAttempts, 3);
    expect(config.retry.delays, const [
      Duration(milliseconds: 250),
      Duration(milliseconds: 500),
    ]);
    expect(const FireCache().ttl, const Duration(minutes: 5));
    expect(const FireCache().maxEntries, 100);
  });

  test('the fake has no emulator and no settings', () {
    expect(() => useEmulator(fire), throwsUnimplementedError);
    expect(() => keepData(fire), throwsUnimplementedError);
  });

  test('refuses a setting that cannot work', () {
    for (final config in [
      const FireConfig(pageSize: 0),
      const FireConfig(metaFields: MetaFields(createdAt: 'a.b')),
      const FireConfig(metaFields: MetaFields(createdAt: 'updatedAt')),
      const FireConfig(metaFields: MetaFields(createdAt: '')),
    ]) {
      expect(() => WonzyFire(firestore, config: config), throwsArgumentError);
    }
  });

  test('renames the fields', () async {
    const names = MetaFields(
      createdAt: 'created_at',
      updatedAt: 'updated_at',
      isDeleted: 'is_deleted',
      deletedAt: 'deleted_at',
      deletedBy: 'deleted_by',
    );
    final fire = WonzyFire(
      firestore,
      config: const FireConfig(metaFields: names),
    );
    await fire.clubs.set(clubId, const Club(name: 'Go'));
    expect(
      (await stored('clubs/$clubId')).keys,
      containsAll([
        'created_at',
        'updated_at',
        'is_deleted',
        'deleted_at',
        'deleted_by',
      ]),
    );
    // The guide says so: the field of this model still has the old name.
    expect((await fire.clubs.get(clubId)).dataOrNull?.createdAt, isNull);
  });

  test('writes the times that the collection asks for', () async {
    final visits = CollectionRef<Visit>(
      fire,
      path: 'visits',
      fromDoc: Visit.fromDoc,
      toMap: (visit) => visit.toMap(),
      times: FireTimes.created,
    );
    await visits.set('a', const Visit(place: 'Hall'));
    final keys = (await stored('visits/a')).keys;
    expect(keys, contains('createdAt'));
    expect(keys, isNot(contains('updatedAt')));
    expect(FireTimes.updated.hasCreated, isFalse);
    expect(FireTimes.updated.hasUpdated, isTrue);
  });

  test('can try more often, or once', () {
    const patient = RetryPolicy(
      maxAttempts: 5,
      delays: [Duration(milliseconds: 200), Duration(seconds: 1)],
    );
    const once = RetryPolicy.none;
    expect(once.maxAttempts, 1);
  });

  test('tells about slow calls only', () {
    FireCall call(Duration duration, {String? path}) => FireCall(
      operation: FireOperation.getList,
      path: path,
      duration: duration,
      documentCount: 0,
      reads: 1,
      isLocal: false,
    );
    expect(
      () {
        logSlowCalls(call(const Duration(milliseconds: 900), path: 'clubs'));
        logSlowCalls(call(const Duration(seconds: 2), path: 'clubs'));
        logSlowCalls(call(const Duration(seconds: 3)));
      },
      prints('getList clubs: 2000 ms\ngetList several collections: 3000 ms\n'),
    );
  });

  test('keeps documents in memory until somebody forgets them', () async {
    var reads = 0;
    final fire = WonzyFire(
      firestore,
      config: FireConfig(observer: (call) => reads += call.reads),
    );
    await fire.clubs.set(clubId, const Club(name: 'Go'));

    final profiles = ClubCollection(
      fire,
      cache: const FireCache(ttl: Duration(minutes: 10), maxEntries: 200),
    );
    final first = await profiles.get(clubId); // One read.
    final again = await profiles.get(clubId); // No read.

    expect(again.dataOrNull?.name, 'Go');
    expect(reads, 1);

    final sameSettings = ClubCollection(
      fire,
      cache: const FireCache(ttl: Duration(minutes: 10), maxEntries: 200),
    );
    await sameSettings.get(clubId);
    expect(reads, 1, reason: 'the memory belongs to the WonzyFire');
    await fire.clubs.get(clubId);
    expect(reads, 2, reason: 'this collection has none');

    fire.clearCache();

    await profiles.get(clubId);
    expect(reads, 3);
  });

  test('a batch does not take the collection of another one', () async {
    final other = WonzyFire(FakeFirestore());
    await expectLater(
      fire.runBatch((batch) => other.clubs.inBatch(batch)),
      throwsStateError,
    );
  });
}
