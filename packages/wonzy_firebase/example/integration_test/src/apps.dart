import 'package:firebase_core/firebase_core.dart';

import 'support.dart';

/// These need the SDK: more than one app or database.
void testApps(FirebaseFirestore Function() db) {
  test('two databases have nothing in common', () async {
    final second = FirebaseFirestore.instanceFor(
      app: db().app,
      databaseId: 'second',
    )..useFirestoreEmulator('localhost', 8080);
    addTearDown(second.terminate);
    final things = newCollection(newFire(db()));
    SoftDeleteCollectionRef<Fields> there() => SoftDeleteCollectionRef(
      newFire(second),
      path: things.nativeReference.path,
      fromDoc: (doc) => doc.data,
      toMap: (fields) => fields,
    );
    (await things.set('a', {'n': 1})).okay;
    expect((await there().get('a')).okay, isNull);

    (await there().set('a', {'n': 2})).okay;
    expect((await things.get('a')).okay!['n'], 1);
    expect((await there().get('a')).okay!['n'], 2);
  });

  // disableNetwork is not enough here: the SDK of Apple platforms still sends
  // transactions after it.
  test('a transaction fails when there is no server', () async {
    final app = await Firebase.initializeApp(
      name: 'nowhere',
      options: Firebase.app().options,
    );
    addTearDown(app.delete);
    final nowhere = FirebaseFirestore.instanceFor(app: app)
      ..useFirestoreEmulator('localhost', 1);
    final fire = newFire(nowhere);
    final things = newCollection(fire);

    final result = await fire.runTransaction((transaction) async {
      await things.inTransaction(transaction).get('a');
    });

    expect(
      result.errorOrNull?.code,
      anyOf(FirestoreErrorCode.unavailable, FirestoreErrorCode.timeout),
    );
  });
}
