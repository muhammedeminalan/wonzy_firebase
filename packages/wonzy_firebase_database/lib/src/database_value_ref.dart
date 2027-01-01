part of 'wonzy_database.dart';

/// One place in the database with a value of type [T].
///
/// ```dart
/// final likes = DatabaseValueRef<int>(
///   db,
///   path: 'posts/{postId}/likes',
///   keys: {'postId': postId},
///   fromNode: (node) => node.value as int,
///   toValue: (likes) => likes,
/// );
/// ```
///
/// When [path] is too long or too deep, which [DatabaseListRef.child] does not
/// check, every call fails with [DatabaseErrorCode.invalidArgument].
final class DatabaseValueRef<T extends Object> {
  /// Creates a reference to [path].
  ///
  /// The arguments are those of a [DatabaseListRef].
  ///
  /// Throws an [ArgumentError] when [path] is not a path, or when one of the
  /// [keys] is missing or cannot be a key.
  DatabaseValueRef(
    WonzyDatabase db, {
    required String path,
    required T Function(DatabaseNode node) fromNode,
    required Object? Function(T value) toValue,
    Map<String, String> keys = const {},
  }) : this._(db, fillPath(path, keys), fromNode, toValue);

  DatabaseValueRef._(this._db, this.path, this._fromNode, this._toValue)
    : key = path.substring(path.lastIndexOf('/') + 1);

  final WonzyDatabase _db;

  /// The full path, such as `rooms/a/messages/b`.
  final String path;

  /// The last part of [path].
  final String key;

  final T Function(DatabaseNode node) _fromNode;
  final Object? Function(T value) _toValue;

  /// The reference of the SDK, for everything that this package does not cover.
  ///
  /// Throws a [DatabaseError] when [path] is not possible, because the SDK of
  /// Apple platforms would stop the app.
  DatabaseReference get nativeReference {
    checkPath(path);
    return _db.nativeDatabase.ref(path);
  }

  /// Reads the value once. `null` when there is none.
  ///
  /// Offline it fails with [DatabaseErrorCode.unavailable], unless something
  /// watches this place. With `setPersistenceEnabled(true)` it can return what
  /// is on the device without saying so, as [DatabaseQuery.getList] does.
  ///
  /// Costs the download of everything below [path].
  @useResult
  Future<DatabaseResult<T?>> get() => _db._guard.run(
    path,
    () async => _decode(
      await _db._guard.read(
        path,
        () async => (await nativeReference.get()).value,
      ),
    ),
  );

  /// The value now and after every change. `null` while there is none.
  ///
  /// It behaves like [DatabaseQuery.watchList].
  @useResult
  Stream<DatabaseResult<T?>> watch() => _db._guard.watch(
    path,
    () => nativeReference,
    (snapshot) => _decode(snapshot.value),
  );

  /// Writes [value] and replaces everything that was below [path].
  ///
  /// The database does not store `null`, nor an empty list or map: writing one
  /// removes what was there.
  ///
  /// Offline it is queued, see [DatabaseReceipt.isConfirmed]. A value that
  /// cannot be stored fails with [DatabaseErrorCode.invalidArgument].
  @useResult
  Future<DatabaseResult<DatabaseReceipt>> set(T value) =>
      _write((reference) => reference.set(_encode(value)));

  /// Changes only what is in [changes], from fields to values.
  ///
  /// A field can be a path such as `address/city`, and `null` removes it. What
  /// does not exist yet is created. All changes are applied together.
  ///
  /// `ServerValue.increment(1)` of the SDK counts without a transaction.
  ///
  /// Offline it is queued, see [DatabaseReceipt.isConfirmed]. Without any
  /// change it fails with [DatabaseErrorCode.invalidArgument].
  @useResult
  Future<DatabaseResult<DatabaseReceipt>> update(
    Map<String, Object?> changes,
  ) => _write((reference) {
    checkChanges(changes, parent: path);
    return reference.update(changes);
  });

  /// Removes the value with everything below it. Succeeds when there is none.
  ///
  /// Offline it is queued, see [DatabaseReceipt.isConfirmed].
  @useResult
  Future<DatabaseResult<DatabaseReceipt>> remove() =>
      _write((reference) => reference.remove());

  /// Writes what [change] makes of the current value, without losing a change
  /// that somebody else makes at the same time. Returns what is stored then.
  ///
  /// ```dart
  /// await seats.runTransaction((free) {
  ///   if (free == null || free == 0) throw const DatabaseAbort(Full.soldOut);
  ///   return free - 1;
  /// });
  /// ```
  ///
  /// [change] can run several times, and the first time often with `null`,
  /// before the SDK knows the value. So it must do nothing else. When it stops
  /// or fails for `null`, the server is asked first, by writing `null` where
  /// nothing may be. Rules that forbid to remove the value then make it
  /// [DatabaseErrorCode.permissionDenied], and not the reason of the abort.
  ///
  /// Returning `null` removes the value. To stop, throw a [DatabaseAbort]; its
  /// reason arrives in [DatabaseError.reason].
  ///
  /// A `ServerValue.timestamp` that it writes is returned as this device
  /// estimates it. Read the value for the time that is stored.
  ///
  /// The whole value is written, without the fields that the model does not
  /// know. For a counter, `ServerValue.increment` in [update] is cheaper, and
  /// works offline.
  ///
  /// Needs the server: after [DatabaseConfig.readTimeout] it fails with
  /// [DatabaseErrorCode.timeout]. It can still be applied after that, and after
  /// [DatabaseErrorCode.disconnected], so read the value before you repeat it.
  /// A [set] of this app at the same place ends it with
  /// [DatabaseErrorCode.aborted].
  @useResult
  Future<DatabaseResult<T?>> runTransaction(T? Function(T? current) change) {
    // The plugins do not bring an exception through in the same way, so it
    // never leaves the handler.
    (Object, StackTrace)? problem;
    var hasEnded = false;

    Transaction handle(Object? raw) {
      if (hasEnded) return Transaction.abort();
      problem = null;
      try {
        final changed = change(_decode(raw));
        return Transaction.success(changed == null ? null : _encode(changed));
      } on Object catch (error, stackTrace) {
        problem = (error, stackTrace);
        // `null` may only mean that the device does not know the value. Writing
        // it makes the server compare: it runs this again, or changes nothing.
        return raw == null ? Transaction.success(null) : Transaction.abort();
      }
    }

    return _db._guard.run(path, () async {
      final TransactionResult result;
      try {
        result = await nativeReference
            .runTransaction(handle)
            .timeout(_db.config.readTimeout);
      } finally {
        hasEnded = true;
      }
      if (problem case (final error, final stackTrace)) {
        Error.throwWithStackTrace(error, stackTrace);
      }
      if (!result.committed) {
        // Android stops it when the app is slow to answer.
        throw DatabaseError(
          DatabaseErrorCode.aborted,
          message: 'The SDK has stopped the transaction.',
          path: path,
        );
      }
      return _decode(result.snapshot.value);
    });
  }

  /// Tells the server to write [value] here when this device disconnects, also
  /// when the app is stopped or the network breaks.
  ///
  /// The server does it once. A sign that somebody is online has to give the
  /// order again after every connection, and before it says "online":
  ///
  /// ```dart
  /// db.watchConnection().listen((isConnected) async {
  ///   if (!isConnected) return;
  ///   await presence.setOnDisconnect(Presence.offline);
  ///   await presence.set(Presence.online);
  /// });
  /// ```
  ///
  /// Offline the order is queued as a write is, and [DatabaseReceipt.settled]
  /// says what became of it. On Android nothing says that the server rejected
  /// it, because the plugin does not wait for the answer. The server can take a
  /// minute to notice that a network broke.
  @useResult
  Future<DatabaseResult<DatabaseReceipt>> setOnDisconnect(T value) =>
      _write((reference) => reference.onDisconnect().set(_encode(value)));

  /// Tells the server to remove the value when this device disconnects.
  ///
  /// See [setOnDisconnect].
  @useResult
  Future<DatabaseResult<DatabaseReceipt>> removeOnDisconnect() =>
      _write((reference) => reference.onDisconnect().remove());

  /// Takes back the orders for this place and everything below it, for example
  /// when the user signs out.
  @useResult
  Future<DatabaseResult<DatabaseReceipt>> cancelOnDisconnect() =>
      _write((reference) => reference.onDisconnect().cancel());

  Future<DatabaseResult<DatabaseReceipt>> _write(
    Future<void> Function(DatabaseReference reference) action,
  ) => _db._guard.write(path, () => action(nativeReference));

  T? _decode(Object? raw) => switch (decodeValue(raw)) {
    null => null,
    final value => _parseNode(
      _fromNode,
      DatabaseNode(key: key, path: path, value: value),
    ),
  };

  Object? _encode(T value) {
    final Object? encoded;
    try {
      encoded = _toValue(value);
    } on Object catch (error, stackTrace) {
      throw DatabaseError(
        DatabaseErrorCode.invalidArgument,
        message: describe(error),
        path: path,
        cause: error,
        stackTrace: stackTrace,
      );
    }
    checkValue(encoded, path);
    return encoded;
  }
}
