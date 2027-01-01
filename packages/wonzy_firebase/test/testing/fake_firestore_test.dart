import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart' show FirestoreErrorCode;
import 'package:wonzy_firebase/testing.dart';

typedef _Json = Map<String, dynamic>;

Matcher _failsWith(String code) =>
    throwsA(isA<FirebaseException>().having((e) => e.code, 'code', code));

/// What the contract suite does not reach through typed collections.
void main() {
  late FakeFirestore db;
  late DateTime now;
  late List<String> asked;

  setUp(() {
    now = DateTime.utc(2027);
    asked = [];
    db = FakeFirestore(clock: () => now)
      ..onRequest = (request) {
        asked.add('$request');
        return null;
      };
  });

  group('requests', () {
    test('have the kinds of Security Rules', () async {
      final a = db.doc('things/a');
      await a.set({'n': 1});
      await a.set({'n': 2});
      await a.update({'n': 3});
      await a.get();
      await db.collection('things').get();
      await db.collection('things').count().get();
      await db.collectionGroup('things').get();
      await db.runTransaction((transaction) => transaction.get(a));
      await a.delete();

      expect(asked, [
        'FakeRequest(create, things/a)',
        'FakeRequest(update, things/a)',
        'FakeRequest(update, things/a)',
        'FakeRequest(get, things/a)',
        'FakeRequest(list, things)',
        'FakeRequest(list, things)',
        'FakeRequest(list, things)',
        'FakeRequest(get, things/a)',
        'FakeRequest(delete, things/a)',
      ]);
    });

    test('show the whole document after a write', () async {
      final data = <_Json?>[];
      db.onRequest = (request) {
        data.add(request.data);
        return null;
      };
      final a = db.doc('things/a');
      await a.set({'n': 1, 'at': FieldValue.serverTimestamp()});
      await a.update({'n': FieldValue.increment(1)});
      await a.delete();

      expect(data, [
        {'n': 1, 'at': now},
        {'n': 2, 'at': now},
        null,
      ]);
    });

    test('fail with the code that is returned', () async {
      const local = {
        FirestoreErrorCode.timeout,
        FirestoreErrorCode.parse,
        FirestoreErrorCode.abortedByCaller,
      };
      for (final code in FirestoreErrorCode.values) {
        db.onRequest = (_) => code;
        await expectLater(
          db.doc('things/a').get(),
          local.contains(code)
              ? throwsArgumentError
              : _failsWith(
                  code.name.replaceAllMapped(
                    RegExp('[A-Z]'),
                    (match) => '-${match[0]!.toLowerCase()}',
                  ),
                ),
        );
      }
    });

    test('wait for the answer', () async {
      final answer = Completer<FirestoreErrorCode?>();
      db.onRequest = (_) => answer.future;
      var isDone = false;
      unawaited(db.doc('things/a').get().whenComplete(() => isDone = true));

      await pumpEventQueue();
      expect(isDone, isFalse);
      answer.complete(null);
      await pumpEventQueue();
      expect(isDone, isTrue);
    });

    test('a read without a server uses the cache', () async {
      final a = db.doc('things/a');
      await a.set({'n': 1});
      db.onRequest = (_) => FirestoreErrorCode.unavailable;

      final found = await a.get();
      expect(found.data(), {'n': 1});
      expect(found.metadata.isFromCache, isTrue);
      await expectLater(db.doc('things/b').get(), _failsWith('unavailable'));
      await expectLater(
        a.get(const GetOptions(source: Source.server)),
        _failsWith('unavailable'),
      );
    });

    test('a read that loses the network uses the cache', () async {
      final a = db.doc('things/a');
      await a.set({'n': 1});
      final answer = Completer<FirestoreErrorCode?>();
      db.onRequest = (_) => answer.future;
      final reads = [a.get(), a.get(const GetOptions(source: Source.server))];
      final offline = expectLater(reads.last, _failsWith('unavailable'));

      await db.disableNetwork();
      answer.complete(null);

      expect((await reads.first).metadata.isFromCache, isTrue);
      await offline;
    });
  });

  group('writes', () {
    test('a batch is atomic', () async {
      db.onRequest = (request) => request.path.endsWith('b')
          ? FirestoreErrorCode.permissionDenied
          : null;
      final batch = db.batch()
        ..set(db.doc('things/a'), {'n': 1})
        ..set(db.doc('things/b'), {'n': 1});

      await expectLater(batch.commit(), _failsWith('permission-denied'));
      expect((await db.doc('things/a').get()).exists, isFalse);
    });

    test('a batch sees its own changes', () async {
      final a = db.doc('things/a');
      final batch = db.batch()
        ..set(a, {'n': 1})
        ..update(a, {'n': FieldValue.increment(1)})
        ..delete(db.doc('things/b'));
      await batch.commit();

      expect((await a.get()).data(), {'n': 2});
      expect(asked.take(3), [
        'FakeRequest(create, things/a)',
        'FakeRequest(update, things/a)',
        'FakeRequest(delete, things/b)',
      ]);
    });

    test('wait offline in their order', () async {
      final a = db.doc('things/a');
      await db.disableNetwork();
      final writes = [
        a.set({'n': 1}),
        a.update({'n': FieldValue.increment(1)}),
        db.doc('things/b').update({'n': 1}),
      ];
      final missing = expectLater(writes.last, _failsWith('not-found'));

      final local = await a.get();
      expect(local.data(), {'n': 2});
      expect(local.metadata.hasPendingWrites, isTrue);
      expect(asked, isEmpty);

      await db.enableNetwork();
      await db.waitForPendingWrites();
      await missing;
      await Future.wait(writes.take(2));
      final saved = await a.get();
      expect(saved.data(), {'n': 2});
      expect(saved.metadata.hasPendingWrites, isFalse);
    });

    test('stay in the queue when the network goes before the answer', () async {
      final answers = [Completer<FirestoreErrorCode?>()];
      db.onRequest = (_) => answers.last.future;
      var isSaved = false;
      final write = db
          .doc('things/a')
          .set({'n': 1})
          .whenComplete(() => isSaved = true);
      await db.disableNetwork();
      answers.last.complete(null);
      await pumpEventQueue();
      expect(isSaved, isFalse);

      answers.add(Completer()..complete(null));
      await db.enableNetwork();
      await write;
      expect((await db.doc('things/a').get()).data(), {'n': 1});
    });

    test('are sent again when the server never answered', () async {
      db.onRequest = (_) => Completer<FirestoreErrorCode?>().future;
      final write = db.doc('things/a').set({'n': 1});
      await pumpEventQueue();

      db.onRequest = null;
      await db.disableNetwork();
      await db.enableNetwork();
      await write;
    });

    for (final late in [null, FirestoreErrorCode.permissionDenied]) {
      test(
        'ignore the answer $late from before the network was lost',
        () async {
          final answers = <Completer<FirestoreErrorCode?>>[];
          db.onRequest = (_) {
            answers.add(Completer());
            return answers.last.future;
          };
          var isSaved = false;
          final write = db
              .doc('things/a')
              .set({'n': 1})
              .whenComplete(() => isSaved = true);
          await pumpEventQueue();
          await db.disableNetwork();
          await db.enableNetwork();
          await pumpEventQueue();
          expect(answers, hasLength(2));

          answers.first.complete(late);
          await pumpEventQueue();
          expect(isSaved, isFalse);
          answers.last.complete(null);
          await write;
        },
      );
    }

    for (final code in [
      FirestoreErrorCode.aborted,
      FirestoreErrorCode.cancelled,
      FirestoreErrorCode.resourceExhausted,
      FirestoreErrorCode.unauthenticated,
      FirestoreErrorCode.unavailable,
      FirestoreErrorCode.unknown,
    ]) {
      test('stay in the queue while the server says ${code.name}', () async {
        db.onRequest = (_) => code;
        var saved = 0;
        void count(_) => saved++;
        final first = db.doc('things/a').set({'n': 1}).then(count);
        await pumpEventQueue();
        expect(saved, 0);

        db.onRequest = null;
        await pumpEventQueue();
        expect(saved, 0);
        await db.enableNetwork();
        await first;

        db.onRequest = (_) => code;
        final second = db.doc('things/a').update({'n': 2}).then(count);
        await pumpEventQueue();
        db.onRequest = null;
        await db.doc('things/b').set({'n': 3});
        await second;
        expect(saved, 2);
      });
    }

    test('a wrong item fails at once, also with a listener', () async {
      final a = db.doc('things/a');
      await a.set({
        'list': [1],
      });
      final events = <Object?>[];
      final listener = a.snapshots().listen(
        (event) => events.add(event.data()),
      );
      addTearDown(listener.cancel);
      await pumpEventQueue();

      for (final wrong in [
        FieldValue.arrayRemove([
          [1],
        ]),
        FieldValue.arrayUnion([FieldValue.serverTimestamp()]),
      ]) {
        await expectLater(a.update({'list': wrong}), throwsArgumentError);
      }
      await a.update({'n': 1});
      expect(events.last, {
        'list': [1],
        'n': 1,
      });
    });

    test('are sent by waiting for them', () async {
      db.onRequest = (_) => FirestoreErrorCode.unavailable;
      unawaited(db.doc('things/a').set({'n': 1}));
      await pumpEventQueue();
      db.onRequest = null;
      await db.waitForPendingWrites();
      expect((await db.doc('things/a').get()).metadata.isFromCache, isFalse);
    });

    test('keep what the caller gave them', () async {
      final tags = ['a'];
      final data = {
        'deep': {'tags': tags},
      };
      await db.disableNetwork();
      final a = db.doc('things/a');
      unawaited(a.set(data));
      unawaited(a.update({'more': tags}));
      tags.add('b');
      data.clear();

      expect((await a.get()).data(), {
        'deep': {
          'tags': ['a'],
        },
        'more': ['a'],
      });
    });

    test('a write and a transaction at once lose no change', () async {
      final a = db.doc('things/a');
      await a.set({'n': 0});
      final answers = <Completer<FirestoreErrorCode?>>[];
      db.onRequest = (request) {
        if (request.kind != FakeRequestKind.update) return null;
        answers.add(Completer());
        return answers.last.future;
      };

      final write = a.update({'n': FieldValue.increment(1)});
      final transaction = db.runTransaction((transaction) async {
        final n = (await transaction.get(a)).data()!['n']! as int;
        transaction.update(a, {'n': n + 10});
      });
      await pumpEventQueue();
      expect(answers, hasLength(2));
      db.onRequest = null;
      // The transaction is first, so the write has to calculate again.
      answers[1].complete(null);
      await transaction;
      answers[0].complete(null);
      await write;

      expect((await a.get()).data(), {'n': 11});
    });

    test('a rejected document stays unknown to the cache', () async {
      final answer = Completer<FirestoreErrorCode?>();
      db.onRequest = (request) =>
          request.kind == FakeRequestKind.create ? answer.future : null;
      final a = db.doc('things/a');
      final write = expectLater(
        a.set({'n': 1}),
        _failsWith('permission-denied'),
      );
      expect((await db.collection('things').get()).size, 1);
      answer.complete(FirestoreErrorCode.permissionDenied);
      await write;

      await db.disableNetwork();
      await expectLater(a.get(), _failsWith('unavailable'));
    });

    test('a transaction gives up after its attempts', () async {
      final a = db.doc('things/a');
      var attempts = 0;
      final result = db.runTransaction((transaction) async {
        attempts++;
        await transaction.get(a);
        await a.set({'n': attempts});
        transaction.delete(a);
      }, maxAttempts: 3);

      await expectLater(result, _failsWith('aborted'));
      expect(attempts, 3);
      expect((await a.get()).data(), {'n': 3});
    });

    test('a transaction tries again after an error that can pass', () async {
      for (final code in [
        FirestoreErrorCode.unavailable,
        FirestoreErrorCode.alreadyExists,
        FirestoreErrorCode.failedPrecondition,
      ]) {
        var requests = 0;
        db.onRequest = (_) => ++requests < 3 ? code : null;
        await db.runTransaction((transaction) async {
          transaction.set(db.doc('things/${code.name}'), {'n': 1});
        });
        expect(requests, 3);

        db.onRequest = (_) => code;
        await expectLater(
          db.runTransaction((transaction) async {
            transaction.delete(db.doc('things/${code.name}'));
          }),
          throwsA(isA<FirebaseException>()),
        );
      }
    });

    test('a transaction stops after an error that is final', () async {
      var requests = 0;
      db.onRequest = (_) {
        requests++;
        return FirestoreErrorCode.permissionDenied;
      };
      await expectLater(
        db.runTransaction((transaction) async {
          transaction.delete(db.doc('things/a'));
        }),
        _failsWith('permission-denied'),
      );
      expect(requests, 1);
    });

    test('a transaction can update what it has written', () async {
      final a = db.doc('things/a');
      await db.runTransaction((transaction) async {
        expect((await transaction.get(a)).exists, isFalse);
        transaction
          ..set(a, {'n': 1})
          ..update(a, {'n': 2});
      });
      expect((await a.get()).data(), {'n': 2});
    });

    test('a transaction does not read after a write', () async {
      final a = db.doc('things/a');
      await expectLater(
        db.runTransaction((transaction) async {
          transaction.set(a, {'n': 1});
          await transaction.get(a);
        }),
        throwsA(isA<AssertionError>()),
      );
      expect((await a.get()).exists, isFalse);
    });

    test('a transaction needs the server', () async {
      await db.disableNetwork();

      await expectLater(
        db.runTransaction((transaction) => transaction.get(db.doc('a/b'))),
        _failsWith('unavailable'),
      );
      await expectLater(
        db.runTransaction((transaction) async {
          transaction.set(db.doc('a/b'), {'n': 1});
        }),
        _failsWith('unavailable'),
      );
    });

    test('a value that cannot be stored changes nothing', () async {
      final a = db.doc('things/a');
      await expectLater(a.set({'n': Object()}), throwsArgumentError);
      await expectLater(a.update({'n': Object()}), throwsArgumentError);

      expect((await db.collection('things').get()).docs, isEmpty);
    });
  });

  test('ids are new, in no order, and the same in every run', () {
    final things = db.collection('things');
    final ids = [for (var i = 0; i < 100; i++) things.doc().id];

    expect(ids.toSet(), hasLength(100));
    expect(ids, everyElement(hasLength(20)));
    expect([...ids]..sort(), isNot(ids));
    expect(FakeFirestore().collection('things').doc().id, ids.first);
  });

  test('references know their place', () {
    final posts = db.doc('clubs/a').collection('posts');

    expect((posts.id, posts.path), ('posts', 'clubs/a/posts'));
    expect(posts.parent, db.doc('clubs/a'));
    expect(posts.doc('b').parent, posts);
    expect(db.collection('clubs').parent, isNull);
    expect({db.doc('clubs/a'), db.doc('clubs/a')}, hasLength(1));
    expect('${db.doc('clubs/a')}', 'DocumentReference(clubs/a)');
  });

  test('a wrong path is an ArgumentError', () {
    for (final call in <void Function()>[
      () => db.doc('a'),
      () => db.doc('a//b'),
      () => db.doc(''),
      () => db.collection('a/b'),
      () => db.collection(''),
      () => db.collectionGroup('a/b/c'),
      () => db.collectionGroup(''),
    ]) {
      expect(call, throwsArgumentError);
    }
  });

  test('a write that does not merge replaces the document', () async {
    final a = db.doc('things/a');
    await a.set({'n': 1, 'old': true});
    await a.set({'n': 2}, SetOptions(merge: false));

    expect((await a.get()).data(), {'n': 2});
  });

  test('what is missing says so', () async {
    final a = db.doc('things/a');
    await a.set({'n': 1});
    final list = await db.collection('things').get();
    for (final call in <dynamic Function()>[
      () => db.app,
      () => db.collection('things').startAtDocument(list.docs.single),
      () => a.withConverter<int>(
        fromFirestore: (_, _) => 1,
        toFirestore: (_, _) => {},
      ),
      () => list.docs.single.get('n'),
      () => db.batch().set(a, {'n': 1}, SetOptions(mergeFields: ['n'])),
    ]) {
      expect(call, throwsUnimplementedError);
    }
    expect('$db', 'FakeFirestore(1 documents)');
  });
}
