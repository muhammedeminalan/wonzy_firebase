import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/firestore/deleted_filter.dart';
import 'package:wonzy_firebase/src/firestore/document_id.dart';
import 'package:wonzy_firebase/src/firestore/fire_call.dart';
import 'package:wonzy_firebase/src/firestore/fire_config.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error_mapper.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';
import 'package:wonzy_firebase/src/firestore/write_scope.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// The reads and writes of one attempt of a transaction.
final class TransactionScope extends WriteScope {
  /// Passes reads and writes on to [_transaction]. The listener is called for
  /// every read.
  TransactionScope(this._transaction, this._onRead);

  /// Only parses. It has no listener for errors, because what this scope throws
  /// ends the transaction, which reports it once.
  static final _reader = FirestoreReader(const FirestoreGuard(FireConfig()));

  final Transaction _transaction;
  final void Function() _onRead;

  /// The transaction of the SDK.
  Transaction get native => giveNative(_transaction);

  /// Reads the document [id] of [collection] from the server. `null` when it
  /// does not exist or [filter] does not let it pass.
  ///
  /// Throws a [FirestoreError] instead of returning a failure, because only an
  /// exception stops a transaction.
  Future<T?> get<T extends Object>(
    CollectionReference<Json> collection,
    String id,
    FromDoc<T> fromDoc, {
    DeletedFilter? filter,
  }) async {
    final ref = attempt(() {
      if (paths.isNotEmpty) {
        // The SDK checks this in debug mode only.
        failMisuse('A transaction must read before it writes.');
      }
      return documentAt(collection, id);
    });
    try {
      _onRead();
      final doc = docFrom(await _transaction.get(ref));
      final result = _reader.parseDocument(doc, fromDoc, filter: filter);
      return switch (result) {
        FireSuccess(:final data) => data,
        FireFailure(:final error) => throw error,
      };
    } on Object catch (error, stackTrace) {
      fail(error, stackTrace);
      throw toFirestoreError(error, stackTrace);
    }
  }

  @override
  void sendSet(DocumentReference<Json> ref, Json data) =>
      _transaction.set(ref, data);

  @override
  void sendUpdate(DocumentReference<Json> ref, Map<Object, Object?> data) =>
      _transaction.update(ref, data);

  @override
  void sendDelete(DocumentReference<Json> ref) => _transaction.delete(ref);
}

/// Runs transactions.
final class TransactionRunner {
  /// Creates a runner. The listener gets the path of every document that
  /// changes when the transaction has ended.
  const TransactionRunner(
    this._db,
    this._guard,
    this._onWrite, {
    required Duration timeout,
    required int maxAttempts,
  }) : _timeout = timeout,
       _maxAttempts = maxAttempts;

  final FirebaseFirestore _db;
  final FirestoreGuard _guard;
  final Duration _timeout;
  final int _maxAttempts;
  final void Function(String path) _onWrite;

  /// Runs [body], again when a document that it read changed meanwhile.
  ///
  /// Throws a [StateError] when [body] reads after a write, or when the
  /// transaction is used after [body] has ended.
  Future<FirestoreResult<T>> run<T>(
    Future<T> Function(TransactionScope transaction) body,
  ) async {
    TransactionScope? last;
    var hasEnded = false;
    var reads = 0;
    Future<FirestoreResult<T>> call() => _guard.once(() async {
      try {
        return await _db.runTransaction(
          (transaction) async {
            if (hasEnded) throw TimeoutException('The caller does not wait.');
            final scope = last = TransactionScope(transaction, () => reads++);
            try {
              final value = await body(scope);
              scope.throwProblem();
              return value;
            } on Object catch (error, stackTrace) {
              scope.fail(error, stackTrace);
              rethrow;
            } finally {
              scope.close();
            }
          },
          timeout: _timeout,
          maxAttempts: _maxAttempts,
        );
      } on Object {
        // On the web the SDK wraps what the body threw, and on Android its own
        // error can come first. The caller needs the original.
        last?.throwProblem();
        rethrow;
      } finally {
        last?.paths.forEach(_onWrite);
      }
    });
    final result = await _guard.observe(
      FireOperation.transaction,
      null,
      call,
      (_) => (
        documentCount: last?.paths.length ?? 0,
        reads: reads,
        isLocal: false,
      ),
      factsOfFailure: () => (documentCount: 0, reads: reads, isLocal: false),
    );
    // After a timeout the body can still be running, and the SDK can start it
    // again. Neither must write now.
    hasEnded = true;
    last?.close();
    if (last?.misuse case final misuse?) throw misuse;
    return result;
  }
}
