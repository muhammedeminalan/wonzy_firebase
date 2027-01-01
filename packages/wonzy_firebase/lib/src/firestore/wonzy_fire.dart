import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/core/fire_clock.dart';
import 'package:wonzy_firebase/src/core/fire_result.dart';
import 'package:wonzy_firebase/src/core/page_result.dart';
import 'package:wonzy_firebase/src/core/read_cache.dart';
import 'package:wonzy_firebase/src/firestore/deleted_filter.dart';
import 'package:wonzy_firebase/src/firestore/fire_config.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';
import 'package:wonzy_firebase/src/firestore/firestore_watcher.dart';
import 'package:wonzy_firebase/src/firestore/firestore_writer.dart';
import 'package:wonzy_firebase/src/firestore/meta_fields.dart';
import 'package:wonzy_firebase/src/firestore/write_payloads.dart';
import 'package:wonzy_firebase/src/firestore/write_receipt.dart';

part 'fields.dart';
part 'fire_query.dart';
part 'typed_collection.dart';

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
  final _caches =
      <
        (String path, FireCache settings),
        ReadCache<String, DocumentSnapshot<Json>, FirestoreError>
      >{};

  late final _guard = FirestoreGuard(config);
  late final _reader = FirestoreReader(_guard);
  late final _watcher = FirestoreWatcher(_guard, _reader);
  late final _writer = FirestoreWriter(_guard, _onWrite);

  /// Forgets every document in memory. Call it when the user signs out.
  void clearCache() {
    for (final cache in _caches.values) {
      cache.clear();
    }
  }

  ReadCache<String, DocumentSnapshot<Json>, FirestoreError> _cacheFor(
    String path,
    FireCache settings,
  ) => _caches[(path, settings)] ??= ReadCache(
    clock: _clock,
    ttl: settings.ttl,
    maxEntries: settings.maxEntries,
  );

  void _onWrite(String path) {
    final slash = path.lastIndexOf('/');
    final collection = path.substring(0, slash);
    for (final MapEntry(key: (cached, _), value: cache) in _caches.entries) {
      if (cached == collection) cache.invalidate(path.substring(slash + 1));
    }
  }
}
