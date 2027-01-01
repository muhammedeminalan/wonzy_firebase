// The code of doc/testing.md, compiled and run.
//
// The examples show the call, and leave out what to do with its result.
// ignore_for_file: unused_result

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/functions.dart';
import 'package:wonzy_firebase/remote_config.dart';
import 'package:wonzy_firebase/storage.dart';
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

/// What the screens of an app know about the account.
// The app of the example has one method, a real one has more.
// ignore: one_member_abstracts
abstract interface class Account {
  Future<AuthResult<FireUser>> signIn(String email, String password);
}

class NoConnection implements Account {
  @override
  Future<AuthResult<FireUser>> signIn(String email, String password) async =>
      const FireFailure(AuthError(AuthErrorCode.unavailable));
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

  test('a test can wait until the server has the writes', () async {
    final db = FakeFirestore();
    final clubs = clubsOf(
      WonzyFire(
        db,
        config: const FireConfig(writeTimeout: Duration(milliseconds: 1)),
      ),
    );
    await db.disableNetwork();
    final receipt = (await clubs.set('a', club)).dataOrNull!;
    var isSaved = false;
    receipt.settled.then((result) => isSaved = result.isSuccess).ignore();
    final answer = Completer<FirestoreErrorCode?>();
    db.onRequest = (_) => answer.future;
    var hasWaited = false;

    Future<void> waitForTheServer() async {
      await db.enableNetwork();
      await db.waitForPendingWrites();
      hasWaited = true;
    }

    final waiting = waitForTheServer();
    await pumpEventQueue();
    expect((isSaved, hasWaited), (false, false));

    answer.complete(null);
    await waiting;
    await pumpEventQueue();
    expect(isSaved, isTrue);
  });

  test('a request says what it wants', () async {
    final db = FakeFirestore();
    final clubs = clubsOf(WonzyFire(db));
    final asked = <String>[];
    db.onRequest = (request) {
      final hasData = request.data == null ? '' : ' with data';
      asked.add('${request.kind.name} ${request.path}$hasData');
      return null;
    };
    await clubs.set('a', club);
    await clubs.set('a', club);
    await clubs.softDelete('a', actorId: 'u1');
    await clubs.restore('a');
    await clubs.get('a');
    await clubs.getList();
    await clubs.count();
    await clubs.hardDelete('a');
    expect(asked, [
      'create clubs/a with data',
      'update clubs/a with data',
      'update clubs/a with data',
      'update clubs/a with data',
      'get clubs/a',
      'list clubs',
      'list clubs',
      'delete clubs/a',
    ]);
  });

  test('the other products need no fake', () async {
    final Account account = NoConnection();
    final result = await account.signIn('a@example.com', 'secret1');
    expect(result.errorOrNull?.code, AuthErrorCode.unavailable);
    const success = FireSuccess<FireUser, AuthError>(FireUser(uid: 'u1'));
    expect(success.dataOrNull?.uid, 'u1');
    expect(
      const <FireError>[
        StorageError(StorageErrorCode.unavailable),
        FunctionsError(FunctionsErrorCode.unavailable, function: 'joinClub'),
        RemoteConfigError(RemoteConfigErrorCode.unavailable),
      ].map((error) => error.isUnexpected),
      everyElement(isFalse),
    );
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
