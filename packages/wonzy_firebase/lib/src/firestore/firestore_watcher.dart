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

  /// How long the server has to answer before an empty cache is a failure.
  ///
  /// Online, the SDK can start with an empty answer of the cache too, for
  /// example when a list that was empty is opened again. Nothing tells it apart
  /// from being offline, except that the answer of the server follows.
  static const patience = Duration(seconds: 2);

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
      (await Future.wait(snapshot.docs.map(_withServerTimes))).nonNulls,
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
    // An answer of the cache is unknown only until there was a real one. After
    // that, an empty list is what the device knows, for example because the
    // user deleted the last document while offline.
    var isKnown = false;
    Timer? waiting;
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
          StreamTransformer<S, S?>.fromHandlers(
            handleData: (snapshot, sink) {
              final before = last;
              final wasKnown = isKnown;
              last = snapshot;
              isKnown = isKnown || !isUnknown(snapshot);
              if (!isKnown) {
                if (before == null) {
                  waiting = Timer(patience, () => sink.add(null));
                }
                return;
              }
              waiting?.cancel();
              if (before == null || !wasKnown || isChanged(before, snapshot)) {
                sink.add(snapshot);
              }
            },
            handleError: (error, stackTrace, sink) {
              waiting?.cancel();
              // Whatever follows an error is news, even when it is the same.
              last = null;
              sink.addError(error, stackTrace);
            },
            handleDone: (sink) {
              waiting?.cancel();
              sink.close();
            },
          ),
        )
        .asyncMap(
          (snapshot) async => snapshot == null
              ? FireFailure<R, FirestoreError>(
                  FirestoreReader.notInCache(
                    'The server has not answered, and the local cache has no '
                    'answer.',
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
      ..onCancel = () {
        waiting?.cancel();
        return subscription.cancel();
      };
  });

  /// Streams of the SDK have `null` for a time that the server has not set
  /// yet. Only a read can ask for an estimate, so this reads the document again
  /// from the local cache, which costs nothing.
  ///
  /// Only the times are taken from there: the document may have changed again,
  /// and may not match the query any more. That is the next event.
  Future<FireDoc?> _withServerTimes(DocumentSnapshot<Json> snapshot) async {
    final doc = docFrom(snapshot);
    if (doc == null || !snapshot.metadata.hasPendingWrites) return doc;
    final local = await _guard.read(
      () => snapshot.reference.get(FirestoreReader.cacheOnly),
    );
    final estimated = switch (local) {
      FireSuccess(:final data) => docFrom(data),
      FireFailure() => null,
    };
    if (estimated == null) return doc;
    return FireDoc(
      id: doc.id,
      path: doc.path,
      data: _withTimes(doc.data, estimated.data),
    );
  }

  static Json _withTimes(Json fields, Json estimates) => {
    for (final MapEntry(:key, :value) in fields.entries)
      key: switch ((value, estimates[key])) {
        (null, final DateTime time) => time,
        (final Json fields, final Json estimates) => _withTimes(
          fields,
          estimates,
        ),
        _ => value,
      },
  };
}
