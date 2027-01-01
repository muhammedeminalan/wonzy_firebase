import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/core/fire_clock.dart';
import 'package:wonzy_firebase/src/core/fire_times.dart';
import 'package:wonzy_firebase/src/core/read_cache.dart';
import 'package:wonzy_firebase/src/firestore/batch_runner.dart';
import 'package:wonzy_firebase/src/firestore/bulk_writer.dart';
import 'package:wonzy_firebase/src/firestore/deleted_filter.dart';
import 'package:wonzy_firebase/src/firestore/document_id.dart';
import 'package:wonzy_firebase/src/firestore/field_rules.dart';
import 'package:wonzy_firebase/src/firestore/fire_config.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';
import 'package:wonzy_firebase/src/firestore/firestore_watcher.dart';
import 'package:wonzy_firebase/src/firestore/firestore_writer.dart';
import 'package:wonzy_firebase/src/firestore/live_pages.dart';
import 'package:wonzy_firebase/src/firestore/meta_fields.dart';
import 'package:wonzy_firebase/src/firestore/read_policy.dart';
import 'package:wonzy_firebase/src/firestore/same_value.dart';
import 'package:wonzy_firebase/src/firestore/transaction_runner.dart';
import 'package:wonzy_firebase/src/firestore/write_payloads.dart';
import 'package:wonzy_firebase/src/firestore/write_receipt.dart';
import 'package:wonzy_firebase/src/firestore/write_scope.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

part 'collection_scopes.dart';
part 'fields.dart';
part 'fire_query.dart';
part 'model_fields.dart';
part 'soft_delete_query.dart';
part 'typed_collection.dart';

typedef _SnapshotCache =
    ReadCache<String, DocumentSnapshot<Json>, FirestoreError>;

/// Keeps documents in memory, so that reading one again costs nothing.
///
/// It is used by reads of single documents only. A document leaves the cache
/// when it is written through the same [WonzyFire]. Changes of other devices
/// are not seen until [ttl] has passed: watch the document when that matters.
@immutable
final class FireCache {
  /// Creates the settings. Both must be positive.
  const FireCache({
    this.ttl = const Duration(minutes: 5),
    this.maxEntries = 100,
  });

  /// How long a document is used after it was read.
  final Duration ttl;

  /// How many documents a collection keeps. The one that was not used for the
  /// longest time goes first.
  final int maxEntries;

  void _check() {
    if (ttl <= Duration.zero) {
      throw ArgumentError.value(ttl, 'ttl', 'must be positive');
    }
    if (maxEntries < 1) {
      throw ArgumentError.value(maxEntries, 'maxEntries', 'must be positive');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is FireCache && other.ttl == ttl && other.maxEntries == maxEntries;

  @override
  int get hashCode => Object.hash(ttl, maxEntries);
}

/// Firestore with typed results, soft delete, pages and receipts for writes.
///
/// Create one for the whole app:
///
/// ```dart
/// final fire = WonzyFire(FirebaseFirestore.instance);
/// ```
///
/// For several databases or Firebase apps, create one for each:
///
/// ```dart
/// final archive = WonzyFire(
///   FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: 'archive'),
/// );
/// ```
///
/// They share nothing. So their settings can differ, and a batch or a
/// transaction of one takes no collection of the other.
final class WonzyFire {
  /// Wraps [nativeFirestore].
  ///
  /// The [clock] says how old a document in memory is. Tests can give their
  /// own.
  ///
  /// Throws an [ArgumentError] when a setting in [config] cannot work.
  WonzyFire(
    this.nativeFirestore, {
    this.config = const FireConfig(),
    FireClock clock = systemClock,
  }) : _clock = clock,
       _meta = MetaPayloads(config.metaFields) {
    checkFireConfig(config);
  }

  /// The SDK, for everything that this package does not cover.
  ///
  /// Writes that go directly to it do not add meta fields, and the memory cache
  /// does not hear about them.
  final FirebaseFirestore nativeFirestore;

  /// The settings.
  final FireConfig config;

  final FireClock _clock;
  final MetaPayloads _meta;

  /// By the path of the collection. Two objects for one collection can have
  /// different settings.
  final _caches = <String, Map<FireCache, _SnapshotCache>>{};

  late final _guard = FirestoreGuard(config);
  late final _reader = FirestoreReader(_guard);
  late final _watcher = FirestoreWatcher(_guard, _reader);
  late final _writer = FirestoreWriter(_guard, _onWrite);
  late final _batches = BatchRunner(nativeFirestore, _guard, _onWrite);
  late final _bulk = BulkWriter(_batches);

  /// Sends several writes that are applied together or not at all.
  ///
  /// ```dart
  /// await fire.runBatch((batch) {
  ///   fire.clubs.inBatch(batch).softDelete(clubId, actorId: userId);
  ///   fire.members.inBatch(batch).hardDelete(memberId);
  /// });
  /// ```
  ///
  /// [body] must not be async and can add up to 500 writes. When one of them is
  /// invalid, or [body] throws, nothing is sent. Like a single write, a batch
  /// is queued while the device is offline.
  ///
  /// Throws a [StateError] when the batch is used after [body] has ended.
  @useResult
  Future<FirestoreResult<WriteReceipt>> runBatch(
    void Function(FireBatch batch) body,
  ) => _batches.run((scope) => body(FireBatch._(this, scope)));

  /// Reads documents and writes what depends on them, without losing a change
  /// that somebody else makes at the same time.
  ///
  /// ```dart
  /// await fire.runTransaction((transaction) async {
  ///   final clubs = fire.clubs.inTransaction(transaction);
  ///   final club = await clubs.get(clubId);
  ///   if (club == null) throw const TransactionAbort(JoinProblem.noSuchClub);
  ///   clubs.update(clubId, (c) => [c.memberCount.set(club.memberCount + 1)]);
  /// });
  /// ```
  ///
  /// Every read must come before the first write. [body] runs again when a
  /// document that it read has changed meanwhile, up to [maxAttempts] times. So
  /// it must not change anything but the database. To stop, throw a
  /// [TransactionAbort]; its reason arrives in [FirestoreError.reason].
  ///
  /// All attempts together have [FireConfig.readTimeout]. A transaction needs
  /// the server: offline it fails. After
  /// [FirestoreErrorCode.timeout] it may still be applied, so read again what
  /// it was about, with [ReadPolicy.serverOnly].
  ///
  /// Throws a [StateError] when [body] reads after a write, unless the write
  /// went to [FireTransaction.nativeTransaction], or uses the
  /// transaction after it has ended, and an [ArgumentError] when [maxAttempts]
  /// is not positive.
  @useResult
  Future<FirestoreResult<R>> runTransaction<R>(
    Future<R> Function(FireTransaction transaction) body, {
    int maxAttempts = 5,
  }) {
    if (maxAttempts < 1) {
      throw ArgumentError.value(maxAttempts, 'maxAttempts', 'must be positive');
    }
    return TransactionRunner(
      nativeFirestore,
      _guard,
      _onWrite,
      timeout: config.readTimeout,
      maxAttempts: maxAttempts,
    ).run((scope) => body(FireTransaction._(this, scope)));
  }

  /// Forgets every document in memory. Call it when the user signs out.
  ///
  /// Reads that are running are not shared with later ones either.
  void clearCache() {
    _reader.forgetRunning();
    for (final cache in _caches.values.expand((caches) => caches.values)) {
      cache.clear(); // Reads that are running must not store their result.
    }
    _caches.clear();
  }

  _SnapshotCache _cacheFor(String path, FireCache settings) =>
      (_caches[path] ??= {})[settings] ??= ReadCache(
        clock: _clock,
        ttl: settings.ttl,
        maxEntries: settings.maxEntries,
      );

  void _onWrite(String path) {
    _reader.forgetRunning();
    final slash = path.lastIndexOf('/');
    final caches = _caches[path.substring(0, slash)];
    if (caches == null) return;
    for (final cache in caches.values) {
      cache.invalidate(path.substring(slash + 1));
    }
  }
}
