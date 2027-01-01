import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_test/flutter_test.dart' show fail;
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

export 'package:firebase_database/firebase_database.dart'
    show FirebaseDatabase, ServerValue;
export 'package:flutter_test/flutter_test.dart';
export 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

typedef Fields = Map<String, Object?>;

/// Does not wait long, because nothing but the emulator has to answer.
WonzyDatabase newDatabase(
  FirebaseDatabase db, {
  Duration readTimeout = const Duration(seconds: 5),
}) => WonzyDatabase(
  db,
  config: DatabaseConfig(
    readTimeout: readTimeout,
    writeTimeout: const Duration(seconds: 2),
  ),
);

/// A new list for every call, so that tests do not see each other.
///
/// [rules] is one of the names in `database.rules.json`.
DatabaseListRef<Fields> newList(WonzyDatabase db, {String rules = 'open'}) =>
    listAt(db, 'runs/${db.nativeDatabase.ref('runs').push().key}/$rules');

/// The list at [path], for example of another device.
DatabaseListRef<Fields> listAt(WonzyDatabase db, String path) =>
    DatabaseListRef<Fields>(
      db,
      path: path,
      fromNode: (node) => {...node.fields, 'key': node.key},
      toValue: (fields) => fields,
    );

/// A number below [list].
DatabaseValueRef<int> counterIn(
  WonzyDatabase db,
  DatabaseListRef<Fields> list,
) => DatabaseValueRef<int>(
  db,
  path: '${list.path}/count',
  fromNode: (node) => node.value as int,
  toValue: (count) => count,
);

/// Waits until [isDone].
Future<void> until(bool Function() isDone) async {
  final end = DateTime.now().add(const Duration(seconds: 10));
  while (!isDone()) {
    if (DateTime.now().isAfter(end)) fail('It did not happen in 10 seconds.');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

extension Keys on List<Fields> {
  /// The keys of the children.
  List<Object?> get keys => [for (final fields in this) fields['key']];
}

extension Okay<T> on DatabaseResult<T> {
  /// The data. Throws the error of a failure, so that a test shows it.
  T get okay => switch (this) {
    FireSuccess(:final data) => data,
    FireFailure(:final error) => throw error,
  };
}
