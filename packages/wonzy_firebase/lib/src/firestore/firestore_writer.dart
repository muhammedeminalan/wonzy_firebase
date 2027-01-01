import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/firestore/document_id.dart';
import 'package:wonzy_firebase/src/firestore/fire_call.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/write_payloads.dart';
import 'package:wonzy_firebase/src/firestore/write_receipt.dart';

/// Writes single documents.
final class FirestoreWriter {
  /// Creates a writer that runs its calls through a guard.
  ///
  /// The listener gets the path of every document that changes: when the write
  /// starts and when the server has answered. Caches drop the document both
  /// times, because a read in between can still return the old version.
  const FirestoreWriter(this._guard, this._onWrite);

  final FirestoreGuard _guard;
  final void Function(String path) _onWrite;

  /// Creates a document with a new id.
  Future<FirestoreResult<AddReceipt>> add(
    CollectionReference<Json> collection,
    WritePayloads payloads,
    Json fields,
  ) async {
    // The SDK makes the id on the device, so it is known without the server.
    final id = collection.doc().id;
    final result = await set(collection, id, payloads, fields);
    return result.map(
      (receipt) =>
          AddReceipt(id: id, status: receipt.status, settled: receipt.settled),
    );
  }

  /// Creates the document [id] or replaces it completely.
  Future<FirestoreResult<WriteReceipt>> set(
    CollectionReference<Json> collection,
    String id,
    WritePayloads payloads,
    Json fields,
  ) => _send(
    FireOperation.set,
    collection,
    id,
    (ref) => ref.set(payloads.create(fields)),
  );

  /// Changes some fields of the document [id], which must exist.
  Future<FirestoreResult<WriteReceipt>> update(
    CollectionReference<Json> collection,
    String id,
    WritePayloads payloads,
    Map<Object, Object?> changes,
  ) => _send(
    FireOperation.update,
    collection,
    id,
    (ref) => ref.update(payloads.update(changes)),
  );

  /// Marks the document [id] as deleted by [actorId], and applies [changes].
  /// It must exist.
  Future<FirestoreResult<WriteReceipt>> softDelete(
    CollectionReference<Json> collection,
    String id,
    WritePayloads payloads, {
    required String actorId,
    Map<Object, Object?> changes = const {},
  }) => _send(
    FireOperation.softDelete,
    collection,
    id,
    (ref) =>
        ref.update(payloads.softDelete(actorId: actorId, changes: changes)),
  );

  /// Undoes a soft delete of the document [id], which must exist.
  Future<FirestoreResult<WriteReceipt>> restore(
    CollectionReference<Json> collection,
    String id,
    WritePayloads payloads, {
    Map<Object, Object?> changes = const {},
  }) => _send(
    FireOperation.restore,
    collection,
    id,
    (ref) => ref.update(payloads.restore(changes)),
  );

  /// Deletes the document [id] for good. A missing document is a success.
  Future<FirestoreResult<WriteReceipt>> hardDelete(
    CollectionReference<Json> collection,
    String id,
  ) => _send(FireOperation.hardDelete, collection, id, (ref) => ref.delete());

  Future<FirestoreResult<WriteReceipt>> _send(
    FireOperation operation,
    CollectionReference<Json> collection,
    String id,
    Future<void> Function(DocumentReference<Json> ref) send,
  ) async {
    final DocumentReference<Json> ref;
    try {
      ref = documentAt(collection, id);
    } on FirestoreError catch (error, stackTrace) {
      return _guard.failure(error, stackTrace);
    }
    return _guard.observe(
      operation,
      ref.path,
      () => _guard.write(() {
        final sent = send(ref);
        _onWrite(ref.path);
        return sent.whenComplete(() => _onWrite(ref.path));
      }),
      (receipt) => (documentCount: 1, reads: 0, isLocal: !receipt.isConfirmed),
    );
  }
}
