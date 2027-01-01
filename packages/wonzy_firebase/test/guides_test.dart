// The code of the guides in doc/, compiled and run.
//
// The code prints, as examples do.
// ignore_for_file: avoid_print, unused_result

import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

import 'support/club.dart';
import 'support/snippets.dart';

String textOf(FirestoreError error) => switch (error.code) {
  FirestoreErrorCode.unavailable ||
  FirestoreErrorCode.timeout => 'You seem to be offline.',
  FirestoreErrorCode.permissionDenied => 'You are not allowed to do that.',
  FirestoreErrorCode.unauthenticated => 'Please sign in again.',
  FirestoreErrorCode.notFound => 'This is gone. Somebody may have deleted it.',
  _ => 'Something went wrong. Please try again.',
};

void main() {
  const clubId = 'a';
  const userId = 'user';
  late FakeFirebaseFirestore firestore;
  late WonzyFire fire;
  late SoftDeleteCollectionRef<Club> clubs;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    fire = WonzyFire(firestore);
    clubs = SoftDeleteCollectionRef<Club>(
      fire,
      path: 'clubs',
      fromDoc: Club.fromDoc,
      toMap: (club) => club.toMap(),
    );
    await clubs.set(clubId, const Club(name: 'Go', members: 200));
  });

  Future<Map<String, Object?>?> stored(String id) async =>
      (await firestore.doc('clubs/$id').get()).data();

  for (final guide in ['soft-delete', 'offline-writes', 'cost', 'errors']) {
    test('every block of $guide.md is in this file', () {
      expectSnippets('doc/$guide.md', sources: ['test/guides_test.dart']);
    });
  }

  group('soft delete', () {
    Future<List<bool>> meta() async {
      final fields = (await stored(clubId))!;
      return [
        fields['isDeleted']! as bool,
        fields['deletedAt'] != null,
        fields['deletedBy'] == userId,
        fields['updatedAt'] != null,
      ];
    }

    test('writes what the table says', () async {
      expect(await meta(), [false, false, false, true]);
      await clubs.softDelete(clubId, actorId: userId);
      expect(await meta(), [true, true, true, true]);
      await clubs.restore(clubId);
      expect(await meta(), [false, false, false, true]);
      await clubs.hardDelete(clubId);
      expect(await stored(clubId), isNull);
    });

    test('can say why', () async {
      await clubs.softDelete(
        clubId,
        actorId: userId,
        changes: (f) => [f['reason'].set('It has no members.')],
      );

      expect(
        await stored(clubId),
        containsPair('reason', 'It has no members.'),
      );
    });

    test('hides the document until somebody asks for it', () async {
      await clubs.softDelete(clubId, actorId: userId);

      final club = await clubs.get(clubId, includeDeleted: true);
      final all = await clubs.includeDeleted().getList();
      final trash = await clubs.onlyDeleted().getList();

      expect(club.dataOrNull?.name, 'Go');
      expect(all.dataOrNull, hasLength(1));
      expect(trash.dataOrNull, hasLength(1));
    });

    test('empties the trash', () async {
      await clubs.set('new', const Club(name: 'New'));
      await clubs.softDelete('new', actorId: userId);
      await clubs.softDelete(clubId, actorId: userId);
      await firestore.doc('clubs/$clubId').update({
        'deletedAt': DateTime.utc(2020),
      });

      await expectLater(() async {
        final monthAgo = DateTime.now().subtract(const Duration(days: 30));
        final old = clubs.onlyDeleted().where(
          (f) => f['deletedAt'].isLessThan(monthAgo),
        );
        final result = await old.hardDeleteAll();
        print('${result.dataOrNull?.count} clubs are gone for good.');
      }, prints('1 clubs are gone for good.\n'));
      expect(await stored(clubId), isNull);
      expect(await stored('new'), isNotNull);
    });

    test('includes documents from before', () async {
      await firestore.doc('clubs/old').set(const Club(name: 'Old').toMap());
      expect((await clubs.count()).dataOrNull, 1);

      final plain = CollectionRef<Club>(
        fire,
        path: 'clubs',
        fromDoc: Club.fromDoc,
        toMap: (club) => club.toMap(),
      );
      final result = await plain.updateAll((f) => [f['isDeleted'].set(false)]);

      expect(result.dataOrNull?.count, 2);
      expect((await clubs.count()).dataOrNull, 2);
    });

    test('is undone', () async {
      await clubs.softDelete(clubId, actorId: userId);
      await clubs.restore(clubId);

      expect((await clubs.get(clubId)).dataOrNull, isNotNull);
    });
  });

  group('offline writes', () {
    test('have three outcomes', () async {
      await expectLater(() async {
        switch (await clubs.update(clubId, (f) => [f['name'].set('Go')])) {
          case FireSuccess(data: WriteReceipt(status: WriteStatus.confirmed)):
            print('Saved.');
          case FireSuccess():
            print(
              'Saved on this device. It is sent when the device is online.',
            );
          case FireFailure(:final error):
            print('That did not work: ${error.code.name}');
        }
      }, prints('Saved.\n'));
    });

    test('tell later whether they were accepted', () async {
      void showError(String text) => fail(text);

      final saved = await clubs.add(const Club(name: 'Chess'));
      if (saved case FireSuccess(data: final receipt)) {
        unawaited(
          receipt.settled.then((answer) {
            if (!answer.isSuccess) showError('The club could not be saved.');
          }),
        );
      }

      expect((await clubs.count()).dataOrNull, 2);
    });

    test('add up, and read from the cache', () async {
      await clubs.update(clubId, (f) => [f['members'].increment(1)]);

      final now = await clubs.getList(policy: ReadPolicy.cacheFirst);

      expect(now.dataOrNull!.single.members, 201);
    });
  });

  group('the cost', () {
    test('is what the observer hears', () async {
      var reads = 0;
      final fire = WonzyFire(
        firestore,
        config: FireConfig(
          observer: (call) {
            reads += call.reads;
            // Such as: FireCall(getList, clubs, 84 ms, 20 documents, 20 reads)
            print(call);
          },
        ),
      );

      await expectLater(
        () => CollectionRef<Club>(
          fire,
          path: 'clubs',
          fromDoc: Club.fromDoc,
          toMap: (club) => club.toMap(),
        ).getList(),
        prints(
          matches(r'FireCall\(getList, clubs, \d+ ms, 1 documents, 1 reads\)'),
        ),
      );
      expect(reads, 1);
    });

    test('is less with pages, counts and memory', () async {
      final page = await clubs.getPage(limit: 20);

      final big = await clubs
          .where((f) => f['members'].isGreaterThan(100))
          .count();

      final cached = SoftDeleteCollectionRef<Club>(
        fire,
        path: 'clubs',
        fromDoc: Club.fromDoc,
        toMap: (club) => club.toMap(),
        cache: const FireCache(ttl: Duration(minutes: 10)),
      );

      final list = await clubs.getList(policy: ReadPolicy.cacheFirst);

      expect(page.dataOrNull!.items, hasLength(1));
      expect(big.dataOrNull, 1);
      expect((await cached.get(clubId)).dataOrNull, isNotNull);
      expect(list.dataOrNull, hasLength(1));
    });
  });

  group('errors', () {
    test('have a text for the user', () {
      for (final code in FirestoreErrorCode.values) {
        expect(textOf(FirestoreError(code)), isNotEmpty);
      }
    });

    test(
      'reach the user, unless the code says that they do not matter',
      () async {
        final shown = <String>[];
        void show(String text) => shown.add(text);
        await firestore.doc('clubs/$clubId').delete();

        final result = await clubs.update(
          clubId,
          (f) => [f['name'].set('Chess')],
        );
        if (result case FireFailure(:final error)) show(textOf(error));
        unawaited(clubs.update(clubId, (f) => [f['views'].increment(1)]));

        expect(shown, ['This is gone. Somebody may have deleted it.']);
      },
    );

    test('are reported when nobody expects them', () async {
      final reported = <FirestoreError>[];
      void report(FirestoreError error, StackTrace? stackTrace) =>
          reported.add(error);
      await firestore.doc('clubs/wrong').set({'isDeleted': false});

      final fire = WonzyFire(
        firestore,
        config: FireConfig(
          onUnexpectedError: (error) => report(error, error.stackTrace),
        ),
      );
      await CollectionRef<Club>(
        fire,
        path: 'clubs',
        fromDoc: Club.fromDoc,
        toMap: (club) => club.toMap(),
      ).get('wrong');

      expect(reported.single.code, FirestoreErrorCode.parse);
      reported.clear();

      final result = await clubs.getList();
      if (result case FireFailure(
        :final error,
      ) when error.code == FirestoreErrorCode.parse) {
        report(error, error.stackTrace);
      }

      expect(reported.single.path, 'clubs/wrong');
    });

    test('do not hide the documents that are right', () async {
      await firestore.doc('clubs/wrong').set({'isDeleted': false});

      final raw = SoftDeleteCollectionRef<FireDoc>(
        fire,
        path: 'clubs',
        fromDoc: (doc) => doc,
        toMap: (doc) => doc.data,
      );

      final docs = (await raw.getList()).dataOrNull ?? [];
      final readable = <Club>[];
      for (final doc in docs) {
        try {
          readable.add(Club.fromDoc(doc));
        } on Object catch (error) {
          print('${doc.path} does not fit: $error');
        }
      }

      expect(docs, hasLength(2));
      expect(readable.single.name, 'Go');
    });

    test('say why a query failed', () async {
      final result = await clubs
          .orderBy((f) => f['name'].ascending())
          .getList();
      if (result case FireFailure(:final error)) print(error.message);

      expect(result.isSuccess, isTrue);
    });
  });

  test('every code is in the guide', () {
    for (final code in FirestoreErrorCode.values) {
      expectText('doc/errors.md', '`${code.name}`');
    }
  });
}
