import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/firestore/fire_call.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/write_receipt.dart';
import 'package:wonzy_firebase/src/firestore/write_scope.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// Runs writes that are applied together or not at all.
final class BatchRunner {
  /// Creates a runner. The listener gets the path of every document that
  /// changes, as in `FirestoreWriter`.
  const BatchRunner(this._db, this._guard, this._onWrite);

  final FirebaseFirestore _db;
  final FirestoreGuard _guard;
  final void Function(String path) _onWrite;

  /// Collects the writes of [body] and sends them.
  ///
  /// Throws a [StateError] when the batch is used after [body] has ended.
  Future<FirestoreResult<WriteReceipt>> run(
    void Function(BatchScope batch) body,
  ) async {
    final batch = _db.batch();
    final scope = BatchScope(batch);
    try {
      // An async function is a valid `void Function`. Its writes after the
      // first await would be missing, without a word.
      final returned = (body as Object? Function(BatchScope))(scope);
      if (returned is Future) {
        returned.ignore();
        throw const FirestoreError(
          FirestoreErrorCode.invalidArgument,
          message: 'The body of a batch must not be async.',
        );
      }
      scope.throwProblem();
    } on Object catch (error, stackTrace) {
      if (scope.misuse case final misuse?) throw misuse;
      return _guard.failure(error, stackTrace);
    } finally {
      scope.close();
    }
    if (scope.paths.isEmpty && !scope.isNativeUsed) {
      return FireSuccess(
        WriteReceipt(
          status: WriteStatus.confirmed,
          settled: Future.value(const FireSuccess(null)),
        ),
      );
    }
    return _guard.observe(
      FireOperation.batch,
      null,
      () => _guard.write(() {
        final sent = batch.commit();
        scope.paths.forEach(_onWrite);
        return sent.whenComplete(() => scope.paths.forEach(_onWrite));
      }),
      (receipt) => (
        documentCount: scope.paths.length,
        reads: 0,
        isLocal: !receipt.isConfirmed,
      ),
    );
  }
}
