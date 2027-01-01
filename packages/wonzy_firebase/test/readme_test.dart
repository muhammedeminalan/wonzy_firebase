// The code of README.md, compiled and run. The last test fails when the README
// has a block that is not in this file or in the test of the generated code.
//
// The code prints and names things that it does not use, as examples do.
// ignore_for_file: avoid_print, unused_local_variable

import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

class Club {
  const Club({required this.name, this.id = '', this.members = 0});

  final String id;
  final String name;
  final int members;
}

SoftDeleteCollectionRef<Club> clubsOf(WonzyFire fire) =>
    SoftDeleteCollectionRef(
      fire,
      path: 'clubs',
      fromDoc: (doc) => Club(
        id: doc.id,
        name: doc.data['name']! as String,
        members: doc.data['members']! as int,
      ),
      toMap: (club) => {'name': club.name, 'members': club.members},
    );

void create() {
  final fire = WonzyFire(FirebaseFirestore.instance);
  final clubs = clubsOf(fire);
}

void createWithReports(
  void Function(FirestoreError error, StackTrace? stackTrace) report,
) {
  final fire = WonzyFire(
    FirebaseFirestore.instance,
    config: FireConfig(
      onUnexpectedError: (error) => report(error, error.stackTrace),
    ),
  );
}

void main() {
  const clubId = 'a';
  const userId = 'user';
  late WonzyFire fire;
  late SoftDeleteCollectionRef<Club> clubs;

  setUp(() async {
    fire = WonzyFire(FakeFirebaseFirestore());
    clubs = clubsOf(fire);
    await clubs.set(clubId, const Club(name: 'Go', members: 29));
  });

  Future<Club?> saved() async => (await clubs.get(clubId)).dataOrNull;

  test('the code that needs an app gets as far as asking for it', () {
    final noApp = throwsA(
      isA<FirebaseException>().having((error) => error.code, 'code', 'no-app'),
    );

    expect(create, noApp);
    expect(() => createWithReports((_, _) {}), noApp);
  });

  test('quick start', () async {
    await expectLater(() async {
      final added = await clubs.add(const Club(name: 'Chess'));

      switch (await clubs.get(clubId)) {
        case FireSuccess(data: final club?):
          print(club.name);
        case FireSuccess():
          print('There is no such club.');
        case FireFailure(:final error):
          print('That did not work: ${error.code.name}');
      }
    }, prints('Go\n'));
    final saved = (await clubs.getList()).dataOrNull!;
    expect(saved, hasLength(2));
    expect(saved.map((club) => club.id), contains(clubId));
  });

  test('queries, pages and streams', () async {
    final shown = <List<Club>>[];
    void showClubs(List<Club> clubs) => shown.add(clubs);
    void showError(FirestoreError error) => fail('$error');

    final query = clubs
        .where((f) => f['members'].isGreaterThan(10))
        .orderBy((f) => f['members'].descending());

    final list = await query.getList();

    final first = await query.getPage(limit: 20);
    final next = first.dataOrNull?.next;
    if (next != null) {
      final second = await query.getPage(limit: 20, after: next);
    }

    final subscription = query.watchList().listen((event) {
      switch (event) {
        case FireSuccess(:final data):
          showClubs(data);
        case FireFailure(:final error):
          showError(error);
      }
    });

    expect(list.dataOrNull, hasLength(1));
    expect(first.dataOrNull?.items, hasLength(1));
    await pumpEventQueue();
    expect(shown.single.single.name, 'Go');
    await subscription.cancel();
  });

  test('an update and its receipt', () async {
    await expectLater(() async {
      final result = await clubs.update(
        clubId,
        (f) => [f['name'].set('Chess club'), f['members'].increment(1)],
      );

      switch (result) {
        case FireSuccess(data: WriteReceipt(status: WriteStatus.confirmed)):
          print('Saved.');
        case FireSuccess(data: final receipt):
          print('Saved on this device. It is sent when the device is online.');
          final answer = await receipt.settled;
          if (!answer.isSuccess) print('The server did not accept it.');
        case FireFailure(:final error):
          print('That did not work: ${error.code.name}');
      }
    }, prints('Saved.\n'));
    expect((await saved())?.name, 'Chess club');
    expect((await saved())?.members, 30);
  });

  test('soft delete', () async {
    final result = await clubs.softDelete(clubId, actorId: userId);

    expect(result.isSuccess, isTrue);
    expect(await saved(), isNull);

    await clubs.softDelete(clubId, actorId: userId);
    await clubs.restore(clubId);
    final trash = await clubs.onlyDeleted().getList();
    await clubs.hardDelete(clubId); // For good.

    expect(trash.dataOrNull, isEmpty);
    expect(await saved(), isNull);
  });

  test('batches and transactions', () async {
    const oldId = 'old';
    const newId = 'new';
    await clubs.set(oldId, const Club(name: 'Old'));
    await clubs.set(newId, const Club(name: 'New'));

    await fire.runBatch((batch) {
      clubs.inBatch(batch)
        ..softDelete(oldId, actorId: userId)
        ..update(newId, (f) => [f['members'].set(1)]);
    });

    final result = await fire.runTransaction((transaction) async {
      final part = clubs.inTransaction(transaction);
      final club = await part.get(clubId);
      if (club == null) throw const TransactionAbort('There is no such club.');
      if (club.members >= 30) throw const TransactionAbort('The club is full.');
      part.update(clubId, (f) => [f['members'].set(club.members + 1)]);
      return club.members + 1;
    });

    final reason =
        result.errorOrNull?.reason; // What was given to TransactionAbort.

    expect(result.dataOrNull, 30);
    expect(reason, isNull);
    expect((await clubs.get(oldId)).dataOrNull, isNull);
    expect((await clubs.get(newId)).dataOrNull?.members, 1);
  });

  test('every block of the README is in this file', () {
    String withoutSpaces(String text) => text.replaceAll(RegExp(r'\s'), '');
    final here = withoutSpaces(
      [
        'test/readme_test.dart',
        'test/codegen/design/club.dart',
        'test/codegen/design/design_test.dart',
      ].map((path) => File(path).readAsStringSync()).join(),
    );
    final blocks = RegExp(r'```dart\n(.*?)```', dotAll: true)
        .allMatches(File('README.md').readAsStringSync())
        .map((match) => match[1]!)
        .toList();

    expect(blocks, hasLength(greaterThan(5)));
    for (final block in blocks) {
      // The imports of this file are sorted, with others in between.
      final parts = block.startsWith('import ') ? block.split('\n') : [block];
      for (final part in parts) {
        expect(here.contains(withoutSpaces(part)), isTrue, reason: part);
      }
    }
  });
}
