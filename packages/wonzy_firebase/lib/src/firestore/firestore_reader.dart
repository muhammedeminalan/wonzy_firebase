import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as sdk;
import 'package:wonzy_firebase/src/core/fire_result.dart';
import 'package:wonzy_firebase/src/core/page_result.dart';
import 'package:wonzy_firebase/src/core/shared_calls.dart';
import 'package:wonzy_firebase/src/firestore/deleted_filter.dart';
import 'package:wonzy_firebase/src/firestore/document_id.dart';
import 'package:wonzy_firebase/src/firestore/fire_config.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/read_policy.dart';

/// Turns a document into a model. Whatever it throws becomes a
/// [FirestoreErrorCode.parse] error with the path of the document.
typedef FromDoc<T> = T Function(FireDoc doc);

/// Points to the document before the next page.
///
/// It holds the whole document, not only its sort values: documents with equal
/// values would otherwise be lost or repeated.
final class DocumentCursor extends PageCursor {
  /// Continues after [document].
  const DocumentCursor(this.document);

  /// The last document of a page.
  final DocumentSnapshot<Json> document;
}

/// Reads documents and turns them into models.
final class FirestoreReader {
  /// Creates a reader that runs its calls through a guard.
  FirestoreReader(this._guard);

  final FirestoreGuard _guard;

  /// By path.
  final _documents =
      SharedCalls<String, FirestoreResult<DocumentSnapshot<Json>>>();
  final _queries =
      SharedCalls<Query<Json>, FirestoreResult<QuerySnapshot<Json>>>();

  /// Makes sure that later reads do not wait for one that is running now.
  ///
  /// Call it after every write, whose result a running read may not have, and
  /// when the user changes.
  void forgetRunning() {
    _documents.clear();
    _queries.clear();
  }

  /// The server, or the cache when the device is offline.
  ///
  /// A time that the server has not set yet is `null` by default. The estimate
  /// makes it usable right after a write, whatever the name of the field.
  static const serverOrCache = GetOptions(
    serverTimestampBehavior: ServerTimestampBehavior.estimate,
  );

  /// The cache only.
  static const cacheOnly = GetOptions(
    source: Source.cache,
    serverTimestampBehavior: ServerTimestampBehavior.estimate,
  );

  static const _serverOnly = GetOptions(
    source: Source.server,
    serverTimestampBehavior: ServerTimestampBehavior.estimate,
  );

  /// Reads the document [id] of [collection] as it is.
  Future<FirestoreResult<DocumentSnapshot<Json>>> getSnapshot(
    CollectionReference<Json> collection,
    String id, {
    ReadPolicy policy = ReadPolicy.serverFirst,
  }) {
    final DocumentReference<Json> ref;
    try {
      ref = documentAt(collection, id);
    } on FirestoreError catch (error, stackTrace) {
      return Future.value(_guard.failure(error, stackTrace));
    }
    return _read(
      policy,
      _documents,
      ref.path,
      ref.get,
      isUnknown: (snapshot) =>
          !snapshot.exists && snapshot.metadata.isFromCache,
      // So a document that does not exist there is known to be missing.
      cacheThrows: true,
      unknown: 'The document is not in the local cache.',
    );
  }

  /// Reads with [policy]. Calls for the same [key] share a read of the server.
  ///
  /// [isUnknown] says whether a snapshot only looks like an answer. With
  /// [cacheThrows], the SDK fails instead when it is asked for the cache only.
  Future<FirestoreResult<S>> _read<K, S>(
    ReadPolicy policy,
    SharedCalls<K, FirestoreResult<S>> shared,
    K key,
    Future<S> Function(GetOptions options) get, {
    required bool Function(S snapshot) isUnknown,
    required String unknown,
    bool cacheThrows = false,
  }) async {
    Future<S> fromCache() async {
      final snapshot = await get(cacheOnly);
      return !cacheThrows && isUnknown(snapshot)
          ? throw notInCache(unknown)
          : snapshot;
    }

    switch (policy) {
      case ReadPolicy.serverOnly:
        // Not shared: a read that is running may be older than what the caller
        // wants to see.
        return _guard.read(() => get(_serverOnly));
      case ReadPolicy.cacheFirst || ReadPolicy.cacheOnly:
        final cached = await _guard.once(fromCache);
        final isAnswer = switch (cached.errorOrNull?.code) {
          FirestoreErrorCode.unavailable || FirestoreErrorCode.timeout => false,
          _ => true,
        };
        if (isAnswer || policy == ReadPolicy.cacheOnly) return cached;
      case ReadPolicy.serverFirst:
    }
    return shared.join(
      key,
      () => _guard.read(() async {
        final snapshot = await get(serverOrCache);
        return isUnknown(snapshot) ? throw notInCache(unknown) : snapshot;
      }, cache: fromCache),
    );
  }

  /// Turns [doc] into a model. `null` when there is none or [filter] does not
  /// let it pass.
  FirestoreResult<T?> parseDocument<T extends Object>(
    FireDoc? doc,
    FromDoc<T> fromDoc, {
    DeletedFilter? filter,
  }) => doc != null && (filter?.allows(doc.data) ?? true)
      ? parse<T?>(doc, fromDoc)
      : FireSuccess<T?, FirestoreError>(null);

  /// Reads every document of [query].
  Future<FirestoreResult<List<T>>> getList<T>(
    Query<Json> query,
    FromDoc<T> fromDoc, {
    ReadPolicy policy = ReadPolicy.serverFirst,
  }) async {
    final result = await _getSnapshot(query, policy);
    return result.flatMap(
      (snapshot) => parseAll(snapshot.docs.map(docFrom).nonNulls, fromDoc),
    );
  }

  /// Reads the next [limit] documents of [query].
  ///
  /// Only the first page can come from the cache. A later one needs the server:
  /// the cache may know a part of it only, which would look like the end.
  Future<FirestoreResult<PageResult<T>>> getPage<T>(
    Query<Json> query,
    FromDoc<T> fromDoc, {
    required int limit,
    required PageProbe probe,
    PageCursor? after,
  }) async {
    if (limit < 1) return _invalid('The limit of a page is $limit.');
    final count = switch (probe) {
      PageProbe.lookahead => limit + 1,
      PageProbe.optimistic => limit,
    };
    final result = switch (after) {
      null => await _getSnapshot(query.limit(count)),
      DocumentCursor(:final document) => await _guard.read(
        () => query.startAfterDocument(document).limit(count).get(_serverOnly),
      ),
      _ => _invalid<QuerySnapshot<Json>>('The cursor is not from Firestore.'),
    };
    return result.flatMap((snapshot) {
      final found = snapshot.docs;
      final docs = found.length > limit ? found.sublist(0, limit) : found;
      final hasNext = switch (probe) {
        // A short page of the cache does not say that the list ends here.
        _ when snapshot.metadata.isFromCache => docs.isNotEmpty,
        PageProbe.lookahead => found.length > limit,
        PageProbe.optimistic => found.length == limit,
      };
      return parseAll(docs.map(docFrom).nonNulls, fromDoc).map(
        (items) => PageResult(
          items: items,
          next: hasNext ? DocumentCursor(docs.last) : null,
          isFromCache: snapshot.metadata.isFromCache,
        ),
      );
    });
  }

  /// Counts the documents of [query] on the server.
  Future<FirestoreResult<int>> count(Query<Json> query) =>
      _guard.read(() async {
        final snapshot = await query.count().get();
        return snapshot.count!;
      });

  /// Adds up [field] in the documents of [query] on the server.
  Future<FirestoreResult<double>> sum(Query<Json> query, String field) =>
      _guard.read(() async {
        final snapshot = await query.aggregate(sdk.sum(field)).get();
        return snapshot.getSum(field) ?? 0;
      });

  /// The mean of [field] in the documents of [query] on the server.
  Future<FirestoreResult<double?>> average(Query<Json> query, String field) =>
      _guard.read(() async {
        final snapshot = await query.aggregate(sdk.average(field)).get();
        return snapshot.getAverage(field);
      });

  /// The size of a part of [references].
  static const referencesPerRead = 500;

  /// Finds every document of [query], from the server and in parts.
  ///
  /// With [isLimited] the query has a limit, and one read returns it all.
  Future<FirestoreResult<List<DocumentReference<Json>>>> references(
    Query<Json> query, {
    required bool isLimited,
  }) async {
    // By path: a document that moves between two reads is found twice.
    final found = <String, DocumentReference<Json>>{};
    DocumentSnapshot<Json>? last;
    while (true) {
      var part = last == null ? query : query.startAfterDocument(last);
      if (!isLimited) part = part.limit(referencesPerRead);
      final result = await _guard.read(() => part.get(_serverOnly));
      switch (result) {
        case FireFailure(:final error):
          return FireFailure(error);
        case FireSuccess(data: QuerySnapshot(:final docs)):
          for (final doc in docs) {
            found[doc.reference.path] = doc.reference;
          }
          if (isLimited || docs.length < referencesPerRead) {
            return FireSuccess(found.values.toList());
          }
          last = docs.last;
      }
    }
  }

  Future<FirestoreResult<QuerySnapshot<Json>>> _getSnapshot(
    Query<Json> query, [
    ReadPolicy policy = ReadPolicy.serverFirst,
  ]) => _read(
    policy,
    _queries,
    query,
    query.get,
    isUnknown: (snapshot) =>
        snapshot.docs.isEmpty && snapshot.metadata.isFromCache,
    unknown: 'The local cache has no document for the query.',
  );

  FirestoreResult<T> _invalid<T>(String message) => _guard.failure(
    FirestoreError(FirestoreErrorCode.invalidArgument, message: message),
    StackTrace.current,
  );

  /// Turns [doc] into a model.
  FirestoreResult<T> parse<T>(FireDoc doc, FromDoc<T> fromDoc) {
    try {
      return FireSuccess(fromDoc(doc));
    } on Object catch (error, stackTrace) {
      return _guard.failure(
        FirestoreError(
          FirestoreErrorCode.parse,
          message: '$error',
          path: doc.path,
          cause: error,
          stackTrace: stackTrace,
        ),
        stackTrace,
      );
    }
  }

  /// Turns [docs] into models. One that does not fit fails them all: a
  /// shorter list would hide it.
  FirestoreResult<List<T>> parseAll<T>(
    Iterable<FireDoc> docs,
    FromDoc<T> fromDoc,
  ) {
    final items = <T>[];
    for (final doc in docs) {
      switch (parse(doc, fromDoc)) {
        case FireSuccess(:final data):
          items.add(data);
        case FireFailure(:final error):
          return FireFailure(error);
      }
    }
    return FireSuccess(items);
  }

  /// An empty answer of the cache means "unknown", not "nothing there".
  static FirestoreError notInCache(String message) =>
      FirestoreError(FirestoreErrorCode.unavailable, message: message);
}
