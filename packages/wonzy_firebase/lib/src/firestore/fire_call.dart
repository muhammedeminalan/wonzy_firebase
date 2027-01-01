import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';

/// What a [FireCall] did.
///
/// A minor version can add values, so end a `switch` with `_`.
enum FireOperation {
  /// Read one document.
  get,

  /// Read every document of a query.
  getList,

  /// Read a page.
  getPage,

  /// Counted documents on the server.
  count,

  /// Added up a field on the server.
  sum,

  /// Calculated the mean of a field on the server.
  average,

  /// Got an event for a document that somebody listens to.
  watch,

  /// Got an event for a query that somebody listens to.
  watchList,

  /// Looked for the documents that a write to a whole query changes.
  findAll,

  /// Created a document, or replaced one.
  set,

  /// Changed some fields of a document.
  update,

  /// Marked a document as deleted.
  softDelete,

  /// Undid a soft delete.
  restore,

  /// Deleted a document for good.
  hardDelete,

  /// Sent several writes together.
  batch,

  /// Ran a transaction.
  transaction,
}

/// Hears about every [FireCall]. Whatever it throws is ignored.
typedef FireObserver = void Function(FireCall call);

/// One call of the SDK, after it has ended.
///
/// For logs, for performance monitoring and for finding out what costs money.
/// It has no id and no value of a field, so it can be sent to other services.
///
/// What does not reach the SDK is not reported: a document that is still in
/// memory, and a read that shares the answer of another one.
@immutable
final class FireCall {
  /// Creates a call, for example to test an observer.
  const FireCall({
    required this.operation,
    required this.path,
    required this.duration,
    required this.documentCount,
    required this.reads,
    required this.isLocal,
    this.errorCode,
  });

  /// What was done.
  final FireOperation operation;

  /// Where, with `{id}` in place of every id: `clubs/{id}/posts`.
  ///
  /// `null` for a batch and a transaction, which can use several collections.
  final String? path;

  /// How long it took, with every retry.
  ///
  /// The first event of a stream has the time since the listener came, and the
  /// later ones have zero.
  final Duration duration;

  /// How many documents were returned or written. For an event of a stream, how
  /// many of them changed. Zero after an error, and for sums and the like.
  final int documentCount;

  /// How many reads Firestore probably bills.
  ///
  /// It is an estimate. A query without a result costs one. An aggregate counts
  /// as one here, but costs one for every 1000 documents. A stream that starts
  /// again within 30 minutes can cost less than what is counted here.
  final int reads;

  /// Whether the server had no part in it: the answer comes from the local
  /// cache, or the write waits in the queue.
  final bool isLocal;

  /// Why it failed. `null` after a success.
  final FirestoreErrorCode? errorCode;

  @override
  String toString() {
    final parts = [
      operation.name,
      ?path,
      '${duration.inMilliseconds} ms',
      '$documentCount documents',
      '$reads reads',
      if (isLocal) 'local',
      if (errorCode case final code?) 'failed: ${code.name}',
    ];
    return 'FireCall(${parts.join(', ')})';
  }
}

/// Replaces the ids in the [path] of a collection or a document.
String pathPattern(String path) => [
  for (final (i, segment) in path.split('/').indexed)
    if (i.isOdd) '{id}' else segment,
].join('/');
