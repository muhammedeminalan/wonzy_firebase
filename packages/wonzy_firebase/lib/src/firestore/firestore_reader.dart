import 'package:cloud_firestore/cloud_firestore.dart' as sdk;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/core/shared_calls.dart';
import 'package:wonzy_firebase/src/firestore/deleted_filter.dart';
import 'package:wonzy_firebase/src/firestore/document_id.dart';
import 'package:wonzy_firebase/src/firestore/fire_call.dart';
import 'package:wonzy_firebase/src/firestore/fire_config.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error_mapper.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/page_split.dart';
import 'package:wonzy_firebase/src/firestore/read_policy.dart';
import 'package:wonzy_firebase/src/firestore/read_source.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// Turns a document into a model. Whatever it throws becomes a
/// [FirestoreErrorCode.parse] error with the path of the document.
typedef FromDoc<T> = T Function(FireDoc doc);

/// Points to the document before the next page.
///
/// It holds the whole document, not only its sort values: documents with equal
/// values would otherwise be lost or repeated.
final class DocumentCursor extends PageCursor {
  /// Continues after [document] in the list that [order] describes.
  const DocumentCursor(this.document, {required this.order});

  /// The last document of a page.
  final DocumentSnapshot<Json> document;

  /// The collection and how it was sorted. In another order, the document is at
  /// another place, and the next page would leave out what lies between.
  final String order;
}

/// Reads documents and turns them into models.
final class FirestoreReader {
  /// Creates a reader that runs its calls through a guard.
  FirestoreReader(this._guard);

  final FirestoreGuard _guard;

  final _documents =
      SharedCalls<Object, FirestoreResult<DocumentSnapshot<Json>>>();
  final _queries = SharedCalls<Object, FirestoreResult<QuerySnapshot<Json>>>();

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
    final DocumentSource source;
    try {
      source = DocumentSource(documentAt(collection, id));
    } on FirestoreError catch (error, stackTrace) {
      return Future.value(_guard.failure(error, stackTrace));
    }
    return _read(source, policy, _documents);
  }

  /// Reads [source]. Equal reads share one call of the server.
  Future<FirestoreResult<S>> _read<S>(
    ReadSource<S> source,
    ReadPolicy policy,
    SharedCalls<Object, FirestoreResult<S>> shared,
  ) async {
    Future<S> fromCache() async {
      final snapshot = await source.get(cacheOnly);
      return source.isUnknownToCache(snapshot) ? throw notInCache : snapshot;
    }

    Future<FirestoreResult<S>> observed(
      Future<FirestoreResult<S>> Function() call, {
      bool Function(FirestoreErrorCode code)? isHidden,
    }) => _guard.observe(
      source.operation,
      source.path,
      call,
      source.factsOf,
      isHidden: isHidden,
    );

    switch (policy) {
      case ReadPolicy.serverOnly:
        // Not shared: a read that is running may be older than what the caller
        // wants to see. Nobody must get it after this one either.
        return observed(
          () => _guard.read(() => source.get(_serverOnly)),
        ).whenComplete(() => shared.forget(source.key));
      case ReadPolicy.cacheOnly:
        return observed(() => _guard.once(fromCache));
      case ReadPolicy.cacheFirst:
        final cached = await observed(
          () => _guard.once(fromCache),
          isHidden: _isNoAnswer, // The server is asked next.
        );
        if (!_isNoAnswer(cached.errorOrNull?.code)) return cached;
      case ReadPolicy.serverFirst:
    }
    return shared.join(
      source.key,
      () => observed(
        () => _guard.read(() async {
          final snapshot = await source.get(serverOrCache);
          return source.isUnknown(snapshot) ? throw notInCache : snapshot;
        }, cache: fromCache),
      ),
    );
  }

  static bool _isNoAnswer(FirestoreErrorCode? code) =>
      code == FirestoreErrorCode.unavailable ||
      code == FirestoreErrorCode.timeout;

  /// An empty answer of the cache means "unknown", not "nothing there".
  static const notInCache = FirestoreError(
    FirestoreErrorCode.unavailable,
    message: 'The server has not answered, and the local cache has no answer.',
  );

  /// Turns [doc] into a model. `null` when there is none or [filter] does not
  /// let it pass.
  FirestoreResult<T?> parseDocument<T extends Object>(
    FireDoc? doc,
    FromDoc<T> fromDoc, {
    DeletedFilter? filter,
  }) => doc != null && (filter?.allows(doc.data) ?? true)
      ? parse<T?>(doc, fromDoc)
      : FireSuccess<T?, FirestoreError>(null);

  /// Reads every document of [query], whose collection is at [path].
  Future<FirestoreResult<List<T>>> getList<T>(
    Query<Json> query,
    FromDoc<T> fromDoc, {
    required String path,
    ReadPolicy policy = ReadPolicy.serverFirst,
  }) async {
    final result = await _read(
      QuerySource(query, FireOperation.getList, path),
      policy,
      _queries,
    );
    return result.flatMap(
      (snapshot) => parseAll(snapshot.docs.map(docFrom).nonNulls, fromDoc),
    );
  }

  /// Reads the next [limit] documents of [query], whose collection is at
  /// [path].
  ///
  /// Only the first page can come from the cache. A later one needs the server:
  /// the cache may know a part of it only, which would look like the end.
  Future<FirestoreResult<PageResult<T>>> getPage<T>(
    Query<Json> query,
    FromDoc<T> fromDoc, {
    required String path,
    required int limit,
    required PageProbe probe,
    required String order,
    PageCursor? after,
  }) async {
    if (limit < 1) return _invalid(invalidLimit(limit));
    Future<FirestoreResult<QuerySnapshot<Json>>> read(
      Query<Json> query,
      ReadPolicy policy,
    ) => _read(
      QuerySource(
        query.limit(probe.countFor(limit)),
        FireOperation.getPage,
        path,
      ),
      policy,
      _queries,
    );
    final result = switch (after) {
      null => await read(query, ReadPolicy.serverFirst),
      DocumentCursor(:final document) when after.order == order => await read(
        query.startAfterDocument(document),
        ReadPolicy.serverOnly,
      ),
      _ => _invalid<QuerySnapshot<Json>>(
        'after is not a cursor of this list in this order.',
      ),
    };
    return result.flatMap((snapshot) {
      final (:docs, :hasMore) = probe.split(snapshot, limit);
      return parseAll(docs.map(docFrom).nonNulls, fromDoc).map(
        (items) => PageResult(
          items: items,
          next: hasMore ? DocumentCursor(docs.last, order: order) : null,
          isFromCache: snapshot.metadata.isFromCache,
        ),
      );
    });
  }

  /// Counts the documents of [query] on the server.
  Future<FirestoreResult<int>> count(
    Query<Json> query, {
    required String path,
  }) => _aggregate(FireOperation.count, path, () async {
    final snapshot = await query.count().get();
    return snapshot.count!;
  });

  /// Adds up [field] in the documents of [query] on the server.
  Future<FirestoreResult<double>> sum(
    Query<Json> query,
    String field, {
    required String path,
  }) => _aggregate(FireOperation.sum, path, () async {
    final snapshot = await query.aggregate(sdk.sum(field)).get();
    return snapshot.getSum(field) ?? 0;
  });

  /// The mean of [field] in the documents of [query] on the server.
  Future<FirestoreResult<double?>> average(
    Query<Json> query,
    String field, {
    required String path,
  }) => _aggregate(FireOperation.average, path, () async {
    final snapshot = await query.aggregate(sdk.average(field)).get();
    return snapshot.getAverage(field);
  });

  Future<FirestoreResult<T>> _aggregate<T>(
    FireOperation operation,
    String path,
    Future<T> Function() call,
  ) => _guard.observe(
    operation,
    path,
    () => _guard.read(call),
    (_) => (documentCount: 0, reads: 1, isLocal: false),
  );

  /// The size of a part of [references].
  static const referencesPerRead = 500;

  /// Finds every document of [query], whose collection is at [path], from the
  /// server and in parts.
  ///
  /// With [isLimited] the query has a limit, and one read returns it all.
  Future<FirestoreResult<List<DocumentReference<Json>>>> references(
    Query<Json> query, {
    required String path,
    required bool isLimited,
  }) async {
    // By path: a document that moves between two reads is found twice.
    final found = <String, DocumentReference<Json>>{};
    DocumentSnapshot<Json>? last;
    while (true) {
      var part = last == null ? query : query.startAfterDocument(last);
      if (!isLimited) part = part.limit(referencesPerRead);
      final result = await _read(
        QuerySource(part, FireOperation.findAll, path),
        ReadPolicy.serverOnly,
        _queries,
      );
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

  /// Says that a page cannot have [limit] documents.
  static String invalidLimit(int limit) => 'The limit of a page is $limit.';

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
          message: describe(error),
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
}
