import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/core/fire_result.dart';
import 'package:wonzy_firebase/src/firestore/deleted_filter.dart';
import 'package:wonzy_firebase/src/firestore/document_id.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';

/// Turns a document into a model. Whatever it throws becomes a
/// [FirestoreErrorCode.parse] error with the path of the document.
typedef FromDoc<T> = T Function(FireDoc doc);

/// Reads documents and turns them into models.
final class FirestoreReader {
  /// Creates a reader that runs its calls through a guard.
  const FirestoreReader(this._guard);

  final FirestoreGuard _guard;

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

  /// Reads the document [id] of [collection]. `null` when it does not exist or
  /// [filter] does not let it pass.
  Future<FirestoreResult<T?>> getDocument<T extends Object>(
    CollectionReference<Json> collection,
    String id,
    FromDoc<T> fromDoc, {
    DeletedFilter? filter,
  }) async {
    final result = await _guard.read<DocumentSnapshot<Json>>(
      () async {
        final snapshot = await documentAt(collection, id).get(serverOrCache);
        if (!snapshot.exists && snapshot.metadata.isFromCache) {
          throw notInCache('The document is not in the local cache.');
        }
        return snapshot;
      },
      cache: () async {
        final snapshot = await documentAt(collection, id).get(cacheOnly);
        return snapshot.exists ? snapshot : null;
      },
    );
    return result.flatMap<T?>(
      (snapshot) =>
          snapshot.exists && (filter?.allows(snapshot.data() ?? {}) ?? true)
          ? parse<T?>(snapshot, fromDoc)
          : FireSuccess<T?, FirestoreError>(null),
    );
  }

  /// Reads every document of [query].
  Future<FirestoreResult<List<T>>> getList<T>(
    Query<Json> query,
    FromDoc<T> fromDoc,
  ) async {
    final result = await _guard.read<QuerySnapshot<Json>>(
      () async {
        final snapshot = await query.get(serverOrCache);
        if (snapshot.docs.isEmpty && snapshot.metadata.isFromCache) {
          throw notInCache('The local cache has no document for the query.');
        }
        return snapshot;
      },
      cache: () async {
        final snapshot = await query.get(cacheOnly);
        return snapshot.docs.isEmpty ? null : snapshot;
      },
    );
    return result.flatMap((snapshot) => parseAll(snapshot.docs, fromDoc));
  }

  /// Turns [snapshot] into a model.
  FirestoreResult<T> parse<T>(
    DocumentSnapshot<Json> snapshot,
    FromDoc<T> fromDoc,
  ) {
    try {
      return FireSuccess(fromDoc(FireDoc.fromSnapshot(snapshot)));
    } on Object catch (error, stackTrace) {
      return _guard.failure(
        FirestoreError(
          FirestoreErrorCode.parse,
          message: '$error',
          path: snapshot.reference.path,
          cause: error,
          stackTrace: stackTrace,
        ),
        stackTrace,
      );
    }
  }

  /// Turns [snapshots] into models. One that does not fit fails them all: a
  /// shorter list would hide it.
  FirestoreResult<List<T>> parseAll<T>(
    List<DocumentSnapshot<Json>> snapshots,
    FromDoc<T> fromDoc,
  ) {
    final items = <T>[];
    for (final snapshot in snapshots) {
      switch (parse(snapshot, fromDoc)) {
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
