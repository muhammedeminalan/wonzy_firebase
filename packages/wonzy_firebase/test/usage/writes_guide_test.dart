// The code of doc/writes.md, compiled and run.
//
// The code prints and names things that it does not use, as examples do.
// ignore_for_file: avoid_print, unused_local_variable, unused_result

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/testing.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import '../codegen/guides/club.dart';
import '../support/snippets.dart';

enum JoinProblem { noSuchClub, isFull }

void main() {
  const clubId = 'a';
  const userId = 'user';
  late FakeFirestore firestore;
  late WonzyFire fire;

  setUp(() async {
    firestore = FakeFirestore();
    fire = WonzyFire(
      firestore,
      config: const FireConfig(retry: RetryPolicy.none),
    );
    await fire.clubs.set(
      clubId,
      const Club(
        name: 'Chess',
        memberCount: 5,
        rating: 4,
        tags: ['youth'],
        address: Address(city: 'Izmir'),
      ),
    );
  });

  Future<Map<String, Object?>> stored(String id) async =>
      (await firestore.doc('clubs/$id').get()).data()!;

  Future<Club?> club(String id) async => (await fire.clubs.get(id)).dataOrNull;

  test('every block is in this file', () {
    expectSnippets(
      'doc/writes.md',
      sources: ['test/usage/writes_guide_test.dart'],
    );
  });

  test('creates documents', () async {
    await expectLater(() async {
      final added = await fire.clubs.add(
        const Club(name: 'Chess club', tags: ['youth']),
      );
      if (added case FireSuccess(:final data)) print('The id is ${data.id}.');
    }, prints(startsWith('The id is ')));

    await fire.clubs.set('go', const Club(name: 'Go club'));
    expect((await club('go'))?.name, 'Go club');

    final id = fire.clubs.newId();
    final picture = 'clubs/$id/picture.jpg';
    await fire.clubs.set(id, const Club(name: 'Rowing club'));
    expect((await club(id))?.name, 'Rowing club');
  });

  test('set replaces the document and brings it back', () async {
    await firestore.doc('clubs/$clubId').update({'more': 1});
    await fire.clubs.softDelete(clubId, actorId: userId);
    await fire.clubs.set(clubId, const Club(name: 'New'));
    expect(await stored(clubId), isNot(contains('more')));
    expect((await club(clubId))?.name, 'New');
  });

  test('changes some fields', () async {
    final result = await fire.clubs.update(
      clubId,
      (c) => [
        c.name.set('Chess and Go'),
        c.memberCount.increment(1),
        c.tags.arrayUnion(['go']),
        c.address.city.set('Ankara'),
      ],
    );
    expect(result.isSuccess, isTrue);
    final changed = (await club(clubId))!;
    expect(changed.name, 'Chess and Go');
    expect(changed.memberCount, 6);
    expect(changed.tags, ['youth', 'go']);
    expect(changed.address?.city, 'Ankara');
  });

  test('has every change of the table', () async {
    await fire.clubs.update(
      clubId,
      (c) => [
        c.rating.delete(),
        c.tags.arrayRemove(['youth']),
        c.openedAt.serverTimestamp(),
        c.address.set(const Address(city: 'Izmir', street: 'Main Street')),
      ],
    );
    final data = await stored(clubId);
    expect(data, isNot(contains('rating')));
    expect(data['tags'], isEmpty);
    expect(data['openedAt'], isNotNull);
    expect((await club(clubId))?.address?.street, 'Main Street');
  });

  test('refuses what cannot be right', () async {
    Future<FirestoreErrorCode?> codeOf(
      Future<FirestoreResult<Object>> call,
    ) async => (await call).errorOrNull?.code;
    expect(
      await codeOf(fire.clubs.update('nobody', (c) => [c.name.set('a')])),
      FirestoreErrorCode.notFound,
    );
    for (final call in [
      fire.clubs.update(clubId, (c) => []),
      fire.clubs.update(clubId, (c) => [c.name.set('a'), c.name.set('b')]),
      fire.clubs.update(clubId, (c) => [c.name.set('')]),
      fire.clubs.update(clubId, (c) => [c.createdAt.set(DateTime.utc(2027))]),
      fire.clubs.softDelete(clubId, actorId: ''),
      fire.runBatch((batch) {
        for (var i = 0; i < 501; i++) {
          fire.clubs.inBatch(batch).hardDelete('$i');
        }
      }),
    ]) {
      expect(await codeOf(call), FirestoreErrorCode.invalidArgument);
    }
  });

  test('only the server knows the result of an increment', () async {
    final result = await fire.clubs.update(
      clubId,
      (c) => [c.memberCount.increment(-6)],
    );
    expect(result.isSuccess, isTrue);
    expect((await club(clubId))?.memberCount, -1);
  });

  test('deletes and restores', () async {
    await fire.clubs.set('go', const Club(name: 'Go'));
    await fire.clubs.softDelete(clubId, actorId: userId);
    await fire.clubs.restore(clubId);
    await fire.clubs.hardDelete(clubId); // For good.
    expect((await firestore.doc('clubs/$clubId').get()).exists, isFalse);
    expect((await fire.clubs.hardDelete('nobody')).isSuccess, isTrue);

    await fire.clubs.softDelete('go', actorId: userId);
    expect(await club('go'), isNull);
    await fire.clubs.restore('go');
    expect((await club('go'))?.name, 'Go');
  });

  test('tells whether the server has it', () async {
    await expectLater(() async {
      final saved = await fire.clubs.update(clubId, (c) => [c.name.set('Go')]);
      if (saved case FireSuccess(:final data)) {
        print(data.isConfirmed ? 'Saved.' : 'Saved on this device.');
        final answer = await data.settled;
        if (!answer.isSuccess) print('The server did not accept it.');
      }
    }, prints('Saved.\n'));
  });

  test('changes every document of a query', () async {
    await fire.clubs.set(
      'b',
      const Club(
        name: 'b',
        address: Address(city: 'Smyrna'),
      ),
    );
    await expectLater(() async {
      final renamed = await fire.clubs
          .where((c) => c.address.city.isEqualTo('Smyrna'))
          .updateAll((c) => [c.address.city.set('Izmir')]);
      switch (renamed) {
        case FireSuccess(:final data):
          print('${data.count} clubs changed.');
        case FireFailure(:final error):
          print('Stopped after ${error.writtenCount ?? 0} clubs.');
      }
    }, prints('1 clubs changed.\n'));
  });

  test('deletes and restores every document of a query', () async {
    await fire.clubs.set('b', const Club(name: 'b'));
    final empty = fire.clubs.where((c) => c.memberCount.isEqualTo(0));
    final trashed = await empty.softDeleteAll(actorId: userId);
    final restored = await fire.clubs.onlyDeleted().restoreAll();
    final gone = await empty.hardDeleteAll();
    for (final result in [trashed, restored, gone]) {
      expect(result.dataOrNull?.count, 1);
    }
    expect((await fire.clubs.count()).dataOrNull, 1);
  });

  test('sends a batch', () async {
    final sent = await fire.runBatch((batch) {
      final clubs = fire.clubs.inBatch(batch);
      final newId = clubs.add(const Club(name: 'Chess club'));
      fire
          .clubPosts(clubId: newId)
          .inBatch(batch)
          .set('hello', const ClubPost(slug: 'hello', title: 'Welcome'));
      clubs.softDelete(clubId, actorId: userId);
    });
    expect(sent.dataOrNull?.isConfirmed, isTrue);
    expect(await club(clubId), isNull);
    final added = (await fire.clubs.getList()).dataOrNull!.single;
    final post = await fire.clubPosts(clubId: added.id).get('hello');
    expect(post.dataOrNull?.title, 'Welcome');
  });

  test('sends a write of the SDK with a batch', () async {
    final counted = await fire.runBatch((batch) {
      batch.nativeBatch.set(fire.nativeFirestore.doc('counters/clubs'), {
        'visits': FieldValue.increment(1),
      }, SetOptions(merge: true));
    });
    expect(counted.isSuccess, isTrue);
    final counter = await firestore.doc('counters/clubs').get();
    expect(counter.data(), {'visits': 1});
  });

  test('reads, then writes', () async {
    Future<String> join() async {
      final joined = await fire.runTransaction((transaction) async {
        final clubs = fire.clubs.inTransaction(transaction);
        final club = await clubs.get(clubId);
        if (club == null) throw const TransactionAbort(JoinProblem.noSuchClub);
        if (club.memberCount >= 30) {
          throw const TransactionAbort(JoinProblem.isFull);
        }
        clubs.update(clubId, (c) => [c.memberCount.set(club.memberCount + 1)]);
        return club.memberCount + 1;
      }, maxAttempts: 3);

      final text = switch (joined) {
        FireSuccess(:final data) => 'You are member number $data.',
        FireFailure(:final error) => switch (error.reason) {
          JoinProblem.noSuchClub => 'This club is gone.',
          JoinProblem.isFull => 'This club is full.',
          _ => 'Please try again.',
        },
      };
      return text;
    }

    expect(await join(), 'You are member number 6.');
    await fire.clubs.update(clubId, (c) => [c.memberCount.set(30)]);
    expect(await join(), 'This club is full.');
    await fire.clubs.hardDelete(clubId);
    expect(await join(), 'This club is gone.');
    await firestore.disableNetwork();
    expect(await join(), 'Please try again.');
  });

  test('offline, a batch is queued and a query fails', () async {
    await firestore.disableNetwork();
    final fire = WonzyFire(
      firestore,
      config: const FireConfig(
        writeTimeout: Duration(milliseconds: 1),
        retry: RetryPolicy.none,
      ),
    );
    final sent = await fire.runBatch(
      (batch) => fire.clubs.inBatch(batch).hardDelete(clubId),
    );
    expect(sent.dataOrNull?.status, WriteStatus.queued);
    final all = await fire.clubs.updateAll((c) => [c.name.set('a')]);
    expect(all.isSuccess, isFalse);
  });
}
