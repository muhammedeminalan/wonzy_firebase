import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/core/fire_clock.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/testing/fake_request.dart';
import 'package:wonzy_firebase/src/testing/fake_values.dart';
import 'package:wonzy_firebase/src/testing/query_parts.dart';

part 'fake_listener.dart';
part 'fake_query.dart';
part 'fake_references.dart';
part 'fake_snapshots.dart';
part 'fake_writes.dart';

/// A Firestore in memory, for tests: a server, and one device with a cache.
///
/// ```dart
/// final fire = WonzyFire(FakeFirestore());
/// final clubs = ClubCollection(fire);
///
/// await clubs.set('a', club);
/// final result = await clubs.get('a');
/// ```
///
/// Everything that this package offers works as with the emulator: filters,
/// orders, pages, streams, batches, transactions, server times and aggregates.
/// Use it for the code of an app that uses collections. It cannot tell you that
///
/// - Security Rules are right. Test them with the emulator.
/// - an index is missing. Only a real project does.
/// - a document is too large, or a field has a name that Firestore reserves.
///
/// [disableNetwork] takes the device offline, and [onRequest] makes calls fail
/// or wait.
///
/// What this package does not use, such as `withConverter`, throws an
/// [UnimplementedError].
final class FakeFirestore implements FirebaseFirestore {
  /// Creates an empty database. It asks [clock] for the server times.
  FakeFirestore({FireClock clock = systemClock}) : _clock = clock;

  final FireClock _clock;

  /// Decides about every call that reaches the server.
  ///
  /// Return `null` to let it pass, or the code with which it fails:
  ///
  /// ```dart
  /// db.onRequest = (request) => request.path.split('/').first == 'admins'
  ///     ? FirestoreErrorCode.permissionDenied
  ///     : null;
  /// ```
  ///
  /// The call waits for a future, so a slow server is a future that takes long,
  /// and one that never completes is a server that does not answer.
  ///
  /// A batch or a transaction asks for every document, and fails as a whole.
  /// A stream asks when it opens and when the device is online again. A change
  /// of a document that does not exist is not asked for, because it fails
  /// anyway.
  ///
  /// As in the SDK, a write only fails with a code that is final, such as
  /// [FirestoreErrorCode.permissionDenied]. With one that can pass, such as
  /// [FirestoreErrorCode.unavailable], it stays in the queue. It is sent again
  /// with the next write, by [enableNetwork] and by [waitForPendingWrites]. A
  /// transaction tries five times.
  ///
  /// Also as in the SDK, a read that is [FirestoreErrorCode.unavailable] uses
  /// the cache, and a stream goes on with it until [enableNetwork] is called.
  ///
  /// [FirestoreErrorCode.timeout], [FirestoreErrorCode.parse] and
  /// [FirestoreErrorCode.abortedByCaller] never come from a server. They throw
  /// an [ArgumentError].
  FutureOr<FirestoreErrorCode?> Function(FakeRequest request)? onRequest;

  final _server = <String, Json>{};

  /// What the device has last seen of each path. `null` means that there was
  /// no document.
  final _cache = <String, Json?>{};

  /// The writes that the server has not answered, oldest first.
  final _queue = <_Write>[];

  final _listeners = <_Listener<Object>>{};

  bool _isOnline = true;
  bool _isSending = false;

  /// Counts how often the network was lost, because an answer to a request
  /// from before must not count.
  int _connection = 0;
  int _idCount = 0;

  Timestamp get _now => Timestamp.fromDate(_clock());

  /// Looks like an id of the SDK, with 20 letters and digits.
  ///
  /// The same in every run, so that a failing test fails again. But not in the
  /// order of creation, so that a test sees when a query has no `orderBy`.
  String _newId() {
    // An odd number below 2^32 makes every result different.
    final mixed = ++_idCount * 2654435761 % 4294967296;
    return 'fake${mixed.toRadixString(36).padLeft(16, '0')}';
  }

  /// Takes the device offline.
  ///
  /// Reads come from the cache then, which has the documents that were read or
  /// written before. Writes wait in a queue.
  @override
  Future<void> disableNetwork() async {
    _isOnline = false;
    _connection++;
    _isSending = false;
    for (final listener in [..._listeners]) {
      listener.disconnect();
    }
  }

  /// Takes the device online again, and sends the writes that wait.
  ///
  /// Use [waitForPendingWrites] to wait for them.
  @override
  Future<void> enableNetwork() async {
    final wasOnline = _isOnline;
    _isOnline = true;
    unawaited(_sendQueue());
    for (final listener in [..._listeners]) {
      if (!wasOnline || listener.isUnreachable) unawaited(listener.connect());
    }
  }

  /// Waits until the server has answered every write that waits now.
  ///
  /// Sends them again when the server could not take them before.
  @override
  Future<void> waitForPendingWrites() {
    unawaited(_sendQueue());
    return Future.wait([
      for (final write in _queue)
        // Its caller hears of the error.
        write.settled.future.catchError((Object _) {}),
    ]);
  }

  @override
  CollectionReference<Json> collection(String collectionPath) {
    _checkPath(collectionPath, isDocument: false);
    return _FakeCollection(this, collectionPath);
  }

  @override
  Query<Json> collectionGroup(String collectionPath) {
    if (collectionPath.isEmpty || collectionPath.contains('/')) {
      throw ArgumentError.value(
        collectionPath,
        'collectionPath',
        'a collection group is the name of a collection',
      );
    }
    return _FakeQuery(this, QueryParts(collectionPath, isGroup: true));
  }

  @override
  DocumentReference<Json> doc(String documentPath) {
    _checkPath(documentPath, isDocument: true);
    return _FakeDocument(this, documentPath);
  }

  static void _checkPath(String path, {required bool isDocument}) {
    final segments = path.split('/');
    if (segments.contains('') || segments.length.isEven != isDocument) {
      throw ArgumentError.value(
        path,
        'path',
        'not the path of a ${isDocument ? 'document' : 'collection'}',
      );
    }
  }

  @override
  WriteBatch batch() => _FakeBatch(this);

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    for (var attempt = 1; ; attempt++) {
      final transaction = _FakeTransaction(this);
      final result = await transactionHandler(transaction);
      if (!_isOnline) throw _exception(FirestoreErrorCode.unavailable);
      transaction._check();
      try {
        if (await _apply(transaction._changes, reads: transaction._reads)) {
          return result;
        }
      } on FirebaseException catch (error) {
        final isFinal =
            _isFinal(error) &&
            !const {
              'already-exists',
              'failed-precondition',
            }.contains(error.code);
        if (isFinal || attempt == maxAttempts) rethrow;
        continue;
      }
      if (attempt == maxAttempts) throw _exception(FirestoreErrorCode.aborted);
    }
  }

  @override
  String toString() => 'FakeFirestore(${_server.length} documents)';

  @override
  dynamic noSuchMethod(Invocation invocation) => _unsupported(invocation);

  /// The documents that the server has, or the part that the device knows,
  /// with the writes that wait.
  Iterable<FoundDoc> _view({required bool isFromCache}) {
    final docs = <String, FoundDoc>{
      for (final MapEntry(key: path, value: fields)
          in (isFromCache ? _cache : _server).entries)
        if (fields != null)
          path: (path: path, fields: fields, isPending: false),
    };
    for (final write in _queue) {
      for (final change in write.changes) {
        final before = docs.remove(change.path)?.fields;
        // An update of a document that is not there changes nothing here. The
        // server decides what happens.
        if (before == null && change.isUpdate) continue;
        if (change.apply(before, PendingTime(write.time)) case final fields?) {
          docs[change.path] = (
            path: change.path,
            fields: fields,
            isPending: true,
          );
        }
      }
    }
    return docs.values;
  }

  /// Whether the device knows that the document at [path] exists, or that it
  /// does not.
  bool _isKnown(String path) =>
      _cache.containsKey(path) ||
      _queue.any(
        (write) => write.changes.any(
          (change) => change.path == path && !change.isUpdate,
        ),
      );

  /// Updates the cache after the server has answered a query: with the
  /// documents that it has found, and with those that it does not find any
  /// more.
  void _remember(QueryParts query) {
    for (final docs in [_server, _cache]) {
      final found = query.run([
        for (final MapEntry(key: path, value: fields) in docs.entries)
          if (fields != null) (path: path, fields: fields, isPending: false),
      ]);
      for (final (:path, fields: _, isPending: _) in found) {
        _cache[path] = _server[path];
      }
    }
  }

  Future<void> _ask(FakeRequest request) async {
    final code = await onRequest?.call(request);
    if (code != null) throw _exception(code, request);
  }

  Future<S> _get<S>(
    Future<void> Function() ask,
    GetOptions? options,
    _Read<S> read,
  ) async {
    final GetOptions(:source, serverTimestampBehavior: times) =
        options ?? const GetOptions();
    if (source != Source.cache && _isOnline) {
      try {
        await ask();
        if (_isOnline) return read(isFromCache: false, times: times);
      } on FirebaseException catch (error) {
        if (!_isUnavailable(error)) rethrow;
      }
    }
    if (source == Source.server) {
      throw _exception(FirestoreErrorCode.unavailable);
    }
    return read(isFromCache: true, times: times);
  }

  /// [P] is the type of the SDK that the stream promises, and [S] the class
  /// of the fake.
  Stream<P> _listen<P extends Object, S extends P>(
    Future<void> Function() ask,
    _Read<S> read, {
    required bool Function(S before, S after) isNews,
    required bool Function(S snapshot) isKnown,
  }) {
    late final _Listener<S> listener;
    final controller = StreamController<P>.broadcast(
      onListen: () {
        _listeners.add(listener);
        unawaited(listener.connect());
      },
      onCancel: () => _listeners.remove(listener..reset()),
    );
    listener = _Listener(this, controller, ask, read, isNews, isKnown);
    return controller.stream;
  }

  void _tellListeners() {
    for (final listener in [..._listeners]) {
      listener.update();
    }
  }

  Future<void> _write(List<_Change> changes) {
    final write = _Write(changes, _now);
    for (final change in changes) {
      // Throws for a value that Firestore cannot store.
      change.apply(const {}, PendingTime(write.time));
    }
    _queue.add(write);
    _tellListeners();
    unawaited(_sendQueue());
    return write.settled.future;
  }

  Future<void> _sendQueue() async {
    if (_isSending || !_isOnline) return;
    _isSending = true;
    final connection = _connection;
    while (_queue.isNotEmpty) {
      final write = _queue.first;
      try {
        // Without an answer the write stays in the queue.
        if (!await _apply(write.changes, isInQueue: true)) return;
        write.settled.complete();
      } on Object catch (error, stackTrace) {
        if (connection != _connection) return;
        if (error is FirebaseException && !_isFinal(error)) break;
        write.settled.completeError(error, stackTrace);
        _queue.remove(write);
        _tellListeners();
      }
    }
    _isSending = false;
  }

  /// Whether the SDK gives up after [error]. It tries again after the others,
  /// see `Datastore::IsPermanentWriteError` in the SDK of Apple platforms.
  static bool _isFinal(FirebaseException error) => !const {
    'aborted',
    'cancelled',
    'resource-exhausted',
    'unauthenticated',
    'unavailable',
    'unknown',
  }.contains(error.code);

  /// Lets the server do all of [changes], or none.
  ///
  /// Returns `false` when it did not: a document in [reads] has changed since,
  /// or the device went offline.
  Future<bool> _apply(
    List<_Change> changes, {
    Map<String, Json?> reads = const {},
    bool isInQueue = false,
  }) async {
    final connection = _connection;
    while (true) {
      final before = {
        for (final change in changes) change.path: _server[change.path],
        ...reads,
      };
      bool isStale(Map<String, Json?> docs) =>
          docs.entries.any((doc) => !identical(_server[doc.key], doc.value));
      final after = <String, Json?>{};
      final time = _now;
      for (final change in changes) {
        final path = change.path;
        final old = after.containsKey(path) ? after[path] : _server[path];
        if (old == null && change.isUpdate) {
          throw _exception(FirestoreErrorCode.notFound, path);
        }
        final fields = after[path] = change.apply(old, time);
        final kind = switch ((old, fields)) {
          (_, null) => FakeRequestKind.delete,
          (null, _) => FakeRequestKind.create,
          _ => FakeRequestKind.update,
        };
        await _ask(
          FakeRequest(
            kind,
            path,
            data: fields == null ? null : decodeFields(fields),
          ),
        );
      }
      if (connection != _connection || isStale(reads)) return false;
      // Another write was faster, so the result would be wrong.
      if (isStale(before)) continue;
      for (final MapEntry(key: path, value: fields) in after.entries) {
        if (fields == null) {
          _server.remove(path);
        } else {
          _server[path] = fields;
        }
      }
      if (isInQueue) {
        _cache.addAll(after);
        _queue.removeAt(0);
      }
      _tellListeners();
      return true;
    }
  }
}

/// Whether the SDK uses its cache after [error], as it does offline.
bool _isUnavailable(Object error) =>
    error is FirebaseException && error.code == 'unavailable';

FirebaseException _exception(FirestoreErrorCode code, [Object? about]) =>
    FirebaseException(
      plugin: 'cloud_firestore',
      code: switch (code) {
        FirestoreErrorCode.permissionDenied => 'permission-denied',
        FirestoreErrorCode.unauthenticated => 'unauthenticated',
        FirestoreErrorCode.notFound => 'not-found',
        FirestoreErrorCode.alreadyExists => 'already-exists',
        FirestoreErrorCode.aborted => 'aborted',
        FirestoreErrorCode.unavailable => 'unavailable',
        FirestoreErrorCode.invalidArgument => 'invalid-argument',
        FirestoreErrorCode.failedPrecondition => 'failed-precondition',
        FirestoreErrorCode.resourceExhausted => 'resource-exhausted',
        FirestoreErrorCode.cancelled => 'cancelled',
        FirestoreErrorCode.unknown => 'unknown',
        FirestoreErrorCode.timeout ||
        FirestoreErrorCode.parse ||
        FirestoreErrorCode.abortedByCaller => throw ArgumentError.value(
          code,
          'code',
          'never comes from a server',
        ),
      },
      message: ['FakeFirestore', ?about].join(': '),
    );

Never _unsupported(Invocation invocation) => throw UnimplementedError(
  'FakeFirestore does not support ${invocation.memberName}.',
);
