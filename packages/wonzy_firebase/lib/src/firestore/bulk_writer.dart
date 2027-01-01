import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/firestore/batch_runner.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/write_receipt.dart';
import 'package:wonzy_firebase/src/firestore/write_scope.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// Adds the write for one document to a batch.
typedef BulkWrite =
    void Function(
      BatchScope batch,
      CollectionReference<Json> collection,
      String id,
    );

/// Writes many documents, one full batch after the other.
final class BulkWriter {
  /// Creates a writer that sends its batches with a runner.
  const BulkWriter(this._runner);

  final BatchRunner _runner;

  /// Calls [write] for each of [documents].
  ///
  /// The next batch waits for the one before. Once one of them is queued the
  /// device is offline, so the rest joins the queue without waiting.
  Future<FirestoreResult<BulkReceipt>> run(
    List<DocumentReference<Json>> documents,
    BulkWrite write,
  ) async {
    final sent = <({int size, Future<FirestoreResult<void>> settled})>[];
    var status = WriteStatus.confirmed;
    for (
      var start = 0;
      start < documents.length;
      start += BatchScope.maxWrites
    ) {
      final part = documents.skip(start).take(BatchScope.maxWrites).toList();
      final call = _runner.run((batch) {
        for (final document in part) {
          write(batch, document.parent, document.id);
        }
      });
      if (status == WriteStatus.queued) {
        sent.add((size: part.length, settled: _settled(call)));
        continue;
      }
      switch (await call) {
        case FireFailure(:final error):
          return FireFailure(_stoppedAfter(start, error));
        case FireSuccess(:final data):
          status = data.status;
          sent.add((size: part.length, settled: data.settled));
      }
    }
    return FireSuccess(
      BulkReceipt(
        count: documents.length,
        status: status,
        settled: _allSettled(sent),
      ),
    );
  }

  static Future<FirestoreResult<void>> _settled(
    Future<FirestoreResult<WriteReceipt>> call,
  ) async => switch (await call) {
    FireSuccess(:final data) => await data.settled,
    FireFailure(:final error) => FireFailure(error),
  };

  /// Waits for every batch, and returns the first failure.
  static Future<FirestoreResult<void>> _allSettled(
    List<({int size, Future<FirestoreResult<void>> settled})> sent,
  ) async {
    var written = 0;
    FirestoreError? firstError;
    for (final (:size, :settled) in sent) {
      switch (await settled) {
        case FireSuccess():
          written += size;
        case FireFailure(:final error):
          firstError ??= error;
      }
    }
    return firstError == null
        ? const FireSuccess(null)
        : FireFailure(_stoppedAfter(written, firstError));
  }

  static FirestoreError _stoppedAfter(int written, FirestoreError error) =>
      FirestoreError(
        error.code,
        message: error.message,
        path: error.path,
        writtenCount: written,
        cause: error.cause,
        stackTrace: error.stackTrace,
      );
}
