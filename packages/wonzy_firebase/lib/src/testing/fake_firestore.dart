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
/// - two filters cannot be in one query, such as two of `contains`. The SDK
///   does, when the app runs in debug mode.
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
  /// db.onRequest = (request) => request.path.startsWith('admins/')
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
  /// [FirestoreErrorCode.timeout], [FirestoreErrorCode.parse] and
  /// [FirestoreErrorCode.abortedByCaller] never come from a server. They throw
  /// an [ArgumentError].
  FutureOr<FirestoreErrorCode?> Function(FakeRequest request)? onRequest;

  final _server = <String, Json>{};

  /// The paths about which the device knows what the server has.
  final _known = <String>{};

  /// The writes that the server has not answered, oldest first.
  final _queue = <_Write>[];

  final _listeners = <_Listener<Object>>{};

  bool _isOnline = true;
  bool _isSending = false;
  int _idCount = 0;

  Timestamp get _now => Timestamp.fromDate(_clock());

  /// Takes the device offline.
  ///
  /// Reads come from the cache then, which has the documents that were read or
  /// written before. Writes wait in a queue.
  @override
  Future<void> disableNetwork() async {
    _isOnline = false;
    for (final listener in [..._listeners]) {
      listener.disconnect();
    }
  }

  /// Takes the device online again, and sends the writes that wait.
  ///
  /// Use [waitForPendingWrites] to wait for them.
  @override
  Future<void> enableNetwork() async {
    if (_isOnline) return;
    _isOnline = true;
    unawaited(_sendQueue());
    for (final listener in [..._listeners]) {
      unawaited(listener.connect());
    }
  }

  /// Waits until the server has answered every write that waits now.
  @override
  Future<void> waitForPendingWrites() => Future.wait([
    for (final write in _queue)
      // Its caller hears of the error.
      write.settled.future.catchError((Object _) {}),
  ]);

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
      if (await _apply(transaction._changes, reads: transaction._reads)) {
        return result;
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
      for (final MapEntry(key: path, value: fields) in _server.entries)
        if (!isFromCache || _known.contains(path))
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
      _known.contains(path) ||
      _queue.any(
        (write) => write.changes.any(
          (change) => change.path == path && !change.isUpdate,
        ),
      );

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
      await ask();
      if (_isOnline) return read(isFromCache: false, times: times);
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
    if (_isSending) return;
    _isSending = true;
    while (_isOnline && _queue.isNotEmpty) {
      final write = _queue.first;
      try {
        // Without an answer the write stays in the queue.
        if (!await _apply(write.changes, isInQueue: true)) continue;
        write.settled.complete();
      } on Object catch (error, stackTrace) {
        write.settled.completeError(error, stackTrace);
        _queue.remove(write);
        _tellListeners();
      }
    }
    _isSending = false;
  }

  /// Lets the server do all of [changes], or none.
  ///
  /// Returns `false` when it did not: a document in [reads] has changed since,
  /// or the device went offline.
  Future<bool> _apply(
    List<_Change> changes, {
    Map<String, Json?> reads = const {},
    bool isInQueue = false,
  }) async {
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
      if (!_isOnline || isStale(reads)) return false;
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
        _known.addAll(after.keys);
        _queue.removeAt(0);
      }
      _tellListeners();
      return true;
    }
  }
}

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
