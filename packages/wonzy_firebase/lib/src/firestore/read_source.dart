import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/firestore/fire_call.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';

/// Something that the SDK can read from the server or from its cache.
abstract base class ReadSource<S> {
  /// Describes a read for the observer.
  const ReadSource(this.operation, this.path);

  /// What the read does.
  final FireOperation operation;

  /// Where it reads, with ids.
  final String path;

  /// Equal for reads that have the same answer.
  Object get key;

  /// Asks the SDK.
  Future<S> get(GetOptions options);

  /// Whether [snapshot] only looks like an answer: an empty answer of the cache
  /// means "unknown", not "nothing there".
  bool isUnknown(S snapshot);

  /// Like [isUnknown], when only the cache was asked.
  bool isUnknownToCache(S snapshot) => isUnknown(snapshot);

  /// What the observer hears about [snapshot].
  CallFacts factsOf(S snapshot);
}

/// One document.
final class DocumentSource extends ReadSource<DocumentSnapshot<Json>> {
  /// Reads the document that [_ref] points to.
  DocumentSource(this._ref) : super(FireOperation.get, _ref.path);

  final DocumentReference<Json> _ref;

  @override
  Object get key => path;

  @override
  Future<DocumentSnapshot<Json>> get(GetOptions options) => _ref.get(options);

  @override
  bool isUnknown(DocumentSnapshot<Json> snapshot) =>
      !snapshot.exists && snapshot.metadata.isFromCache;

  /// The SDK throws for a document that the cache does not know. So one that
  /// does not exist there is known to be missing.
  @override
  bool isUnknownToCache(DocumentSnapshot<Json> snapshot) => false;

  @override
  CallFacts factsOf(DocumentSnapshot<Json> snapshot) => (
    documentCount: snapshot.exists ? 1 : 0,
    reads: snapshot.metadata.isFromCache ? 0 : 1,
    isLocal: snapshot.metadata.isFromCache,
  );
}

/// The documents of a query.
final class QuerySource extends ReadSource<QuerySnapshot<Json>> {
  /// Reads [_query], whose collection is at [path].
  QuerySource(this._query, super.operation, super.path);

  final Query<Json> _query;

  @override
  Object get key => _query;

  @override
  Future<QuerySnapshot<Json>> get(GetOptions options) => _query.get(options);

  @override
  bool isUnknown(QuerySnapshot<Json> snapshot) =>
      snapshot.docs.isEmpty && snapshot.metadata.isFromCache;

  @override
  CallFacts factsOf(QuerySnapshot<Json> snapshot) {
    final count = snapshot.docs.length;
    final isLocal = snapshot.metadata.isFromCache;
    return (
      documentCount: count,
      reads: switch (count) {
        _ when isLocal => 0,
        0 => 1, // The price of a query without a result.
        _ => count,
      },
      isLocal: isLocal,
    );
  }
}
