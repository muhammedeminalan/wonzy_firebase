import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart' show FirestoreErrorCode;
import 'package:wonzy_firebase/testing.dart';

typedef _Json = Map<String, dynamic>;

/// What the contract suite does not reach through typed collections.
void main() {
  final now = DateTime.utc(2027);
  late FakeFirestore db;
  setUp(() => db = FakeFirestore(clock: () => now));

  /// Everything that [stream] says until now.
  List<T> heardFrom<T>(Stream<T> stream) {
    final heard = <T>[];
    final subscription = stream.listen(heard.add);
    addTearDown(subscription.cancel);
    return heard;
  }

  test('tell a local write, and that the server has it', () async {
    final a = db.doc('things/a');
    final heard = heardFrom(a.snapshots(includeMetadataChanges: true));
    await pumpEventQueue();
    await a.set({'at': FieldValue.serverTimestamp()});
    await pumpEventQueue();

    expect(
      [
        for (final snapshot in heard)
          [snapshot.data(), snapshot.metadata.hasPendingWrites],
      ],
      [
        [null, false],
        [
          {'at': null},
          true,
        ],
        [
          {'at': Timestamp.fromDate(now)},
          false,
        ],
      ],
    );
  });

  test('ignore changes of the metadata unless they are wanted', () async {
    final a = db.doc('things/a');
    await a.set({'n': 1});
    final one = heardFrom(a.snapshots());
    final all = heardFrom(db.collection('things').snapshots());
    await pumpEventQueue();
    await a.set({'n': 1});
    await pumpEventQueue();

    expect([one, all], [hasLength(1), hasLength(1)]);
  });

  test('start with the cache, and then ask the server', () async {
    final a = db.doc('things/a');
    await a.set({'n': 1});
    final answer = Completer<FirestoreErrorCode?>();
    db.onRequest = (_) => answer.future;
    final heard = heardFrom(a.snapshots(includeMetadataChanges: true));
    final unknown = heardFrom(
      db.doc('things/b').snapshots(includeMetadataChanges: true),
    );

    await pumpEventQueue();
    expect(heard.map((snapshot) => snapshot.metadata.isFromCache), [true]);
    expect(unknown, isEmpty);
    answer.complete(null);
    await pumpEventQueue();
    expect(heard.map((snapshot) => snapshot.metadata.isFromCache), [
      true,
      false,
    ]);
    expect(unknown.single.exists, isFalse);
  });

  test('follow the network', () async {
    final heard = heardFrom(
      db.collection('things').snapshots(includeMetadataChanges: true),
    );
    await pumpEventQueue();
    await db.disableNetwork();
    await pumpEventQueue();
    expect(heard, hasLength(2));
    await db.enableNetwork();
    await pumpEventQueue();

    expect(heard.map((snapshot) => snapshot.metadata.isFromCache), [
      false,
      true,
      false,
    ]);
  });

  test('ignore an answer from before the network was lost', () async {
    final answers = <Completer<FirestoreErrorCode?>>[];
    db.onRequest = (_) {
      answers.add(Completer());
      return answers.last.future;
    };
    final heard = heardFrom(
      db.doc('things/a').snapshots(includeMetadataChanges: true),
    );
    await pumpEventQueue();
    await db.disableNetwork();
    await db.enableNetwork();
    await pumpEventQueue();
    expect(answers, hasLength(2));

    answers.first.complete(null);
    await pumpEventQueue();
    expect(heard.single.metadata.isFromCache, isTrue);
    answers.last.complete(null);
    await pumpEventQueue();
    expect(heard.last.metadata.isFromCache, isFalse);
  });

  test('go on with the cache while there is no server', () async {
    db.onRequest = (_) => FirestoreErrorCode.unavailable;
    final events = <(int, bool)>[];
    final things = db.collection('things');
    final listener = things
        .snapshots(includeMetadataChanges: true)
        .listen(
          (event) => events.add((event.size, event.metadata.isFromCache)),
        );
    addTearDown(listener.cancel);
    await pumpEventQueue();
    expect(events, [(0, true)]);

    db.onRequest = null;
    await db.enableNetwork();
    await pumpEventQueue();
    expect(events.last, (0, false));
  });

  test('end for good with an error', () async {
    db.onRequest = (_) => FirestoreErrorCode.permissionDenied;
    final errors = <Object>[];
    final heard = <Object>[];
    final subscription = db
        .collection('things')
        .snapshots()
        .listen(heard.add, onError: errors.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();
    db.onRequest = null;
    await db.doc('things/a').set({});
    await pumpEventQueue();

    expect(errors.single, isA<FirebaseException>());
    expect(heard, isEmpty);
  });

  test('a cancelled stream hears nothing and can be used again', () async {
    final stream = db.collection('things').snapshots();
    final heard = <int>[];
    void listen(QuerySnapshot<_Json> snapshot) => heard.add(snapshot.size);
    await stream.listen(listen).cancel();
    await db.doc('things/a').set({});
    await pumpEventQueue();
    expect(heard, isEmpty);

    final subscription = stream.listen(listen);
    addTearDown(subscription.cancel);
    await pumpEventQueue();
    expect(heard, [1]);
  });

  test('a list says what has changed', () async {
    final things = db.collection('things');
    for (final (i, id) in ['a', 'b', 'c'].indexed) {
      await things.doc(id).set({'n': i});
    }
    final heard = heardFrom(things.orderBy('n').snapshots());
    await pumpEventQueue();
    final batch = db.batch()
      ..delete(things.doc('a'))
      ..update(things.doc('b'), {'n': 9})
      ..set(things.doc('d'), {'n': 5});
    await batch.commit();
    await pumpEventQueue();

    List<(DocumentChangeType, String, int, int)> changes(int i) => [
      for (final change in heard[i].docChanges)
        (change.type, change.doc.id, change.oldIndex, change.newIndex),
    ];
    expect(changes(0), [
      (DocumentChangeType.added, 'a', -1, 0),
      (DocumentChangeType.added, 'b', -1, 1),
      (DocumentChangeType.added, 'c', -1, 2),
    ]);
    expect(heard[1].docs.map((doc) => doc.id), ['c', 'd', 'b']);
    expect(changes(1), [
      (DocumentChangeType.removed, 'a', 0, -1),
      (DocumentChangeType.added, 'd', -1, 1),
      (DocumentChangeType.modified, 'b', 2, 2),
    ]);
  });
}
