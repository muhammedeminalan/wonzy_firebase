import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/core/fire_result.dart';
import 'package:wonzy_firebase/src/firestore/deleted_filter.dart';
import 'package:wonzy_firebase/src/firestore/document_id.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';
import 'package:wonzy_firebase/src/firestore/same_value.dart';

/// Listens to documents and turns them into models.
///
/// It asks the SDK for changes of the metadata too, although it hides most of
/// them. Otherwise a device that was offline would never hear that a document
/// or a list is really empty: for the SDK only the metadata changes then.
final class FirestoreWatcher {
  /// Creates a watcher.
  const FirestoreWatcher(this._guard, this._reader);

  final FirestoreGuard _guard;
  final FirestoreReader _reader;

  /// Listens to the document [id] of [collection]. `null` when it does not
  /// exist or [filter] does not let it pass.
  Stream<FirestoreResult<T?>> watchDocument<T extends Object>(
    CollectionReference<Json> collection,
    String id,
    FromDoc<T> fromDoc, {
    DeletedFilter? filter,
  }) => _watch<DocumentSnapshot<Json>, T?>(
    open: () =>
        documentAt(collection, id).snapshots(includeMetadataChanges: true),
    isUnknown: (snapshot) => !snapshot.exists && snapshot.metadata.isFromCache,
    isChanged: (before, after) => !sameValue(before.data(), after.data()),
    read: (snapshot) async => _reader.parseDocument(
      await _withServerTimes(snapshot),
      fromDoc,
      filter: filter,
    ),
  );

  /// Listens to every document of [query].
  Stream<FirestoreResult<List<T>>> watchList<T>(
    Query<Json> query,
    FromDoc<T> fromDoc,
  ) => _watch<QuerySnapshot<Json>, List<T>>(
    open: () => query.snapshots(includeMetadataChanges: true),
    isUnknown: (snapshot) =>
        snapshot.docs.isEmpty && snapshot.metadata.isFromCache,
    isChanged: (_, after) => after.docChanges.isNotEmpty,
    read: (snapshot) async => _reader.parseAll(
      await Future.wait(snapshot.docs.map(_withServerTimes)),
      fromDoc,
    ),
  );

  /// Every listener gets its own stream of the SDK, opened when it starts to
  /// listen and cancelled with it.
  Stream<FirestoreResult<R>> _watch<S, R>({
    required Stream<S> Function() open,
    required bool Function(S snapshot) isUnknown,
    required bool Function(S before, S after) isChanged,
    required Future<FirestoreResult<R>> Function(S snapshot) read,
  }) => Stream.multi((listener) {
    S? last;
    final Stream<S> snapshots;
    try {
      snapshots = open();
    } on Object catch (error, stackTrace) {
      listener.add(_guard.failure(error, stackTrace));
      unawaited(listener.close());
      return;
    }
    final subscription = snapshots
        .transform(
          StreamTransformer<S, S>.fromHandlers(
            handleData: (snapshot, sink) {
              final before = last;
              last = snapshot;
              if (before == null ||
                  isUnknown(before) != isUnknown(snapshot) ||
                  isChanged(before, snapshot)) {
                sink.add(snapshot);
              }
            },
            handleError: (error, stackTrace, sink) {
              // Whatever follows an error is news, even when it is the same.
              last = null;
              sink.addError(error, stackTrace);
            },
          ),
        )
        .asyncMap(
          (snapshot) async => isUnknown(snapshot)
              ? FireFailure<R, FirestoreError>(
                  FirestoreReader.notInCache(
                    'The device is offline and the local cache has no answer.',
                  ),
                )
              : await read(snapshot),
        )
        .listen(
          listener.add,
          onError: (Object error, StackTrace stackTrace) =>
              listener.add(_guard.failure(error, stackTrace)),
          onDone: listener.close,
        );
    listener
      ..onPause = subscription.pause
      ..onResume = subscription.resume
      ..onCancel = subscription.cancel;
  });

  /// Streams of the SDK have `null` for a time that the server has not set
  /// yet. Only a read can ask for an estimate, so this reads the document again
  /// from the local cache, which costs nothing.
  Future<DocumentSnapshot<Json>> _withServerTimes(
    DocumentSnapshot<Json> snapshot,
  ) async {
    if (!snapshot.metadata.hasPendingWrites) return snapshot;
    final local = await _guard.read(
      () => snapshot.reference.get(FirestoreReader.cacheOnly),
    );
    return switch (local) {
      FireSuccess(:final data) when data.exists => data,
      _ => snapshot,
    };
  }
}
