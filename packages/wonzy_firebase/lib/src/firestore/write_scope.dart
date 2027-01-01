import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/firestore/document_id.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/write_payloads.dart';

/// The writes of one batch or of one attempt of a transaction.
///
/// A write that cannot be right throws, and the scope remembers it: nothing is
/// sent then, even when the caller caught the exception.
abstract base class WriteScope {
  /// The path of every document that was written, in order.
  final paths = <String>[];

  /// What went wrong first.
  ({Object error, StackTrace stackTrace})? get problem => _problem;
  ({Object error, StackTrace stackTrace})? _problem;

  /// A mistake in the code of the caller, which must not become a result.
  StateError? get misuse => _misuse;
  StateError? _misuse;

  bool _isOpen = true;

  /// Whether the caller got the object of the SDK, and may have written with
  /// it.
  bool get isNativeUsed => _isNativeUsed;
  bool _isNativeUsed = false;

  /// Hands over the object of the SDK that this scope wraps.
  N giveNative<N>(N native) => attempt(() {
    _isNativeUsed = true;
    return native;
  });

  /// Passes a write on to the SDK.
  void sendSet(DocumentReference<Json> ref, Json data);

  /// Passes a write on to the SDK.
  void sendUpdate(DocumentReference<Json> ref, Map<Object, Object?> data);

  /// Passes a write on to the SDK.
  void sendDelete(DocumentReference<Json> ref);

  /// Creates a document and returns its new id.
  String add(
    CollectionReference<Json> collection,
    WritePayloads payloads,
    Json fields,
  ) {
    final id = collection.doc().id;
    set(collection, id, payloads, fields);
    return id;
  }

  /// Creates the document [id] or replaces it completely.
  void set(
    CollectionReference<Json> collection,
    String id,
    WritePayloads payloads,
    Json fields,
  ) => _write(collection, id, (ref) => sendSet(ref, payloads.create(fields)));

  /// Changes some fields of the document [id], which must exist.
  void update(
    CollectionReference<Json> collection,
    String id,
    WritePayloads payloads,
    Map<Object, Object?> changes,
  ) => _write(
    collection,
    id,
    (ref) => sendUpdate(ref, payloads.update(changes)),
  );

  /// Marks the document [id] as deleted by [actorId], and applies [changes].
  /// It must exist.
  void softDelete(
    CollectionReference<Json> collection,
    String id,
    WritePayloads payloads, {
    required String actorId,
    Map<Object, Object?> changes = const {},
  }) => _write(
    collection,
    id,
    (ref) => sendUpdate(
      ref,
      payloads.softDelete(actorId: actorId, changes: changes),
    ),
  );

  /// Undoes a soft delete of the document [id], which must exist.
  void restore(
    CollectionReference<Json> collection,
    String id,
    WritePayloads payloads, {
    Map<Object, Object?> changes = const {},
  }) => _write(
    collection,
    id,
    (ref) => sendUpdate(ref, payloads.restore(changes)),
  );

  /// Deletes the document [id] for good.
  void hardDelete(CollectionReference<Json> collection, String id) =>
      _write(collection, id, sendDelete);

  void _write(
    CollectionReference<Json> collection,
    String id,
    void Function(DocumentReference<Json> ref) send,
  ) => attempt(() {
    checkWrite();
    final ref = documentAt(collection, id);
    send(ref);
    paths.add(ref.path);
  });

  /// Throws when no further write fits.
  void checkWrite() {}

  /// Runs a call of the caller, and remembers what it throws.
  T attempt<T>(T Function() call) {
    if (!_isOpen) {
      throw _misuse ??= StateError(
        'A batch or a transaction was used after its body had ended. '
        'Is an await missing?',
      );
    }
    try {
      return call();
    } on Object catch (error, stackTrace) {
      fail(error, stackTrace);
      rethrow;
    }
  }

  /// Makes sure that nothing is sent.
  void fail(Object error, StackTrace stackTrace) =>
      _problem ??= (error: error, stackTrace: stackTrace);

  /// Like [fail], for a mistake in the code of the caller.
  Never failMisuse(String message) => throw _misuse ??= StateError(message);

  /// Refuses every later call.
  void close() => _isOpen = false;

  /// Throws what went wrong, if anything did.
  void throwProblem() {
    if (_misuse case final misuse?) throw misuse;
    if (_problem case (:final error, :final stackTrace)) {
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}

/// The writes of a batch.
final class BatchScope extends WriteScope {
  /// Collects writes in [_batch].
  BatchScope(this._batch);

  /// How many writes a batch holds.
  ///
  /// Firestore used to have the same limit. Now it only limits the size of a
  /// request, which nobody can count.
  static const maxWrites = 500;

  final WriteBatch _batch;

  /// The batch of the SDK.
  WriteBatch get native => giveNative(_batch);

  @override
  void checkWrite() {
    if (paths.length == maxWrites) {
      throw const FirestoreError(
        FirestoreErrorCode.invalidArgument,
        message: 'A batch holds at most $maxWrites writes.',
      );
    }
  }

  @override
  void sendSet(DocumentReference<Json> ref, Json data) => _batch.set(ref, data);

  @override
  void sendUpdate(DocumentReference<Json> ref, Map<Object, Object?> data) =>
      _batch.update(ref, data);

  @override
  void sendDelete(DocumentReference<Json> ref) => _batch.delete(ref);
}
