import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';
import 'package:wonzy_firebase_database/src/database_config.dart';
import 'package:wonzy_firebase_database/src/database_error.dart';
import 'package:wonzy_firebase_database/src/database_error_mapper.dart';
import 'package:wonzy_firebase_database/src/database_guard.dart';
import 'package:wonzy_firebase_database/src/database_keys.dart';
import 'package:wonzy_firebase_database/src/database_node.dart';
import 'package:wonzy_firebase_database/src/database_receipt.dart';
import 'package:wonzy_firebase_database/src/query_shape.dart';

part 'database_list_ref.dart';
part 'database_query.dart';
part 'database_value_ref.dart';

/// The Realtime Database with typed results, pages and receipts for writes.
///
/// Create one for the whole app:
///
/// ```dart
/// final db = WonzyDatabase(FirebaseDatabase.instance);
/// ```
final class WonzyDatabase {
  /// Wraps [nativeDatabase].
  ///
  /// Throws an [ArgumentError] when a setting in [config] cannot work.
  WonzyDatabase(this.nativeDatabase, {this.config = const DatabaseConfig()})
    : _guard = DatabaseGuard(nativeDatabase, config) {
    checkDatabaseConfig(config);
  }

  /// The SDK, for everything that this package does not cover.
  final FirebaseDatabase nativeDatabase;

  /// The settings.
  final DatabaseConfig config;

  final DatabaseGuard _guard;

  /// Writes to several places at once: all of it or nothing.
  ///
  /// The keys of [changes] are paths from the root of the database, and `null`
  /// removes what is there:
  ///
  /// ```dart
  /// await db.update({
  ///   messages.child(key).path: message.toJson(),
  ///   'rooms/$roomId/lastMessage': message.text,
  ///   'drafts/$userId/$roomId': null,
  /// });
  /// ```
  ///
  /// Each value replaces everything at its path. One path must not be inside of
  /// another. A mistake in one of them fails with
  /// [DatabaseErrorCode.invalidArgument], and nothing is sent.
  ///
  /// Offline the whole update is queued, see [DatabaseReceipt.isConfirmed].
  @useResult
  Future<DatabaseResult<DatabaseReceipt>> update(
    Map<String, Object?> changes,
  ) => _guard.write(null, () {
    checkChanges(changes);
    return nativeDatabase.ref().update(changes);
  });

  /// Whether this device is connected to the server, now and after every
  /// change.
  ///
  /// The first event is usually `false`, because the SDK connects when it is
  /// used. An app that shows this to the user waits a moment first. On Android
  /// the SDK also disconnects after about a minute in which nothing is watched.
  ///
  /// The server runs the orders of [DatabaseValueRef.setOnDisconnect] once. So
  /// give them again at every `true`.
  Stream<bool> watchConnection() => nativeDatabase
      .ref('.info/connected')
      .onValue
      .map((event) => event.snapshot.value == true);
}
