// The code of doc/testing.md, compiled and run.
//
// The examples show the call, and leave out what to do with its result.
// ignore_for_file: unused_result

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/testing.dart';

import '../support/club.dart';
import '../support/snippets.dart';

SoftDeleteCollectionRef<Club> clubsOf(WonzyFire fire) =>
    SoftDeleteCollectionRef<Club>(
      fire,
      path: 'clubs',
      fromDoc: Club.fromDoc,
      toMap: (club) => club.toMap(),
    );

class ClubNames extends StatelessWidget {
  const ClubNames(this.clubs, {super.key});

  final SoftDeleteCollectionRef<Club> clubs;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: FireBuilder(
      query: clubs.orderBy((f) => f['name'].ascending()),
      builder: (context, result) => Column(
        children: [
          for (final club in result?.dataOrNull ?? const <Club>[])
            Text(club.name),
        ],
      ),
    ),
  );
}

void main() {
  const club = Club(name: 'Chess', members: 3);

  test('every block of the guide is in this file', () {
    expectSnippets('doc/testing.md', sources: ['test/testing/guide_test.dart']);
  });

  test('a new club is at the top of the list', () async {
    final fire = WonzyFire(FakeFirestore());
    final clubs = clubsOf(fire);
    await clubs.set('a', const Club(name: 'Chess', members: 3));
    await clubs.set('b', const Club(name: 'Go', members: 20));

    final result = await clubs
        .orderBy((f) => f['members'].descending())
        .getList();

    expect(result.dataOrNull?.map((club) => club.name), ['Go', 'Chess']);
  });

  test('a clock sets the server times', () async {
    final db = FakeFirestore(clock: () => DateTime.utc(2027));
    await clubsOf(WonzyFire(db)).set('a', club);

    final saved = (await db.doc('clubs/a').get()).data()!;
    expect('${saved['createdAt']}', contains('1798761600'));
  });

  test('a call fails', () async {
    final db = FakeFirestore();
    final clubs = clubsOf(WonzyFire(db));
    await clubs.set('a', club);
    db.onRequest = (request) => request.kind == FakeRequestKind.update
        ? FirestoreErrorCode.permissionDenied
        : null;

    final result = await clubs.update('a', (f) => [f['name'].set('Go')]);

    expect(result.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
  });

  test('a write waits for the network', () async {
    final db = FakeFirestore();
    final clubs = clubsOf(
      WonzyFire(
        db,
        config: const FireConfig(writeTimeout: Duration(milliseconds: 1)),
      ),
    );

    await db.disableNetwork();
    final receipt = (await clubs.set('a', club)).dataOrNull!;
    expect(receipt.status, WriteStatus.queued);

    await db.enableNetwork();
    expect((await receipt.settled).isSuccess, isTrue);
  });

  testWidgets('the screen hears about a new club', (tester) async {
    final clubs = clubsOf(WonzyFire(FakeFirestore()));
    await tester.pumpWidget(ClubNames(clubs));
    await tester.pumpAndSettle();
    expect(find.text('Chess'), findsNothing);

    await clubs.set('a', const Club(name: 'Chess', members: 3));
    await tester.pumpAndSettle();
    expect(find.text('Chess'), findsOneWidget);
  });
}
