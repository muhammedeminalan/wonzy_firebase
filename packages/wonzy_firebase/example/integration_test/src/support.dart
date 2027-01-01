import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart' show Timeout, fail;
import 'package:flutter_test/flutter_test.dart' as flutter_test show test;
import 'package:wonzy_firebase/wonzy_firebase.dart';

export 'package:cloud_firestore/cloud_firestore.dart'
    show FieldPath, FirebaseFirestore, GeoPoint, Timestamp;
export 'package:flutter_test/flutter_test.dart' hide test;
export 'package:wonzy_firebase/wonzy_firebase.dart';

typedef Fields = Map<String, Object?>;

/// A test that may take its time.
///
/// After 500 writes, a runner of GitHub is busy for 15 seconds. A test that
/// runs into its timeout goes on in the background, and breaks the next one.
void test(String description, FutureOr<void> Function() body) =>
    flutter_test.test(
      description,
      body,
      timeout: const Timeout(Duration(minutes: 5)),
    );

/// Waits for a slow machine too, because the emulator always answers.
WonzyFire newFire(
  FirebaseFirestore db, {
  Duration readTimeout = const Duration(minutes: 1),
  Duration writeTimeout = const Duration(minutes: 1),
  PageProbe pageProbe = PageProbe.lookahead,
}) => WonzyFire(
  db,
  config: FireConfig(
    readTimeout: readTimeout,
    writeTimeout: writeTimeout,
    pageProbe: pageProbe,
    retry: RetryPolicy.none,
  ),
);

/// A new collection for every call, so that tests do not see each other.
///
/// [rules] is one of the names in `firestore.rules`.
SoftDeleteCollectionRef<Fields> newCollection(
  WonzyFire fire, {
  String rules = 'open',
}) => SoftDeleteCollectionRef<Fields>(
  fire,
  path: 'runs/${fire.nativeFirestore.collection('runs').doc().id}/$rules',
  fromDoc: (doc) => {...doc.data, 'id': doc.id},
  toMap: (fields) => fields,
);

/// Waits until [isDone].
Future<void> until(bool Function() isDone) async {
  final end = DateTime.now().add(const Duration(seconds: 30));
  while (!isDone()) {
    if (DateTime.now().isAfter(end)) fail('It did not happen in 30 seconds.');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

extension Ids on FirestoreResult<List<Fields>> {
  /// The ids of the documents. Throws the error of a failure.
  List<Object?> get ids => [for (final fields in okay) fields['id']];
}

extension Okay<T> on FirestoreResult<T> {
  /// The data. Throws the error of a failure, so that a test shows it.
  T get okay => switch (this) {
    FireSuccess(:final data) => data,
    FireFailure(:final error) => throw error,
  };
}
