// Compares wonzy_firebase with plain cloud_firestore against the emulator.
// docs/benchmarks.md says how to run it and what came out.
//
// The output is the result, so it is printed.
// ignore_for_file: avoid_print

import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';
import 'package:wonzy_firebase_example/club.dart';
import 'package:wonzy_firebase_example/firebase.dart';

const _documents = 500;
const _warmUp = 20;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await connectToEmulator();
  final fire = WonzyFire(db);
  final path = 'runs/bench${DateTime.now().millisecondsSinceEpoch}/open';
  final raw = db.collection(path);
  final clubs = _clubsAt(fire, path);
  final cached = _clubsAt(
    fire,
    path,
    cache: const FireCache(ttl: Duration(hours: 1)),
  );
  await _fill(raw);
  const serverOnly = GetOptions(source: Source.server);
  const cacheOnly = GetOptions(source: Source.cache);
  final sorted = raw.where('isDeleted', isEqualTo: false).orderBy('name');
  final typed = clubs.orderBy((f) => f['name'].ascending());

  print('| Operation | cloud_firestore | wonzy_firebase | Difference |');
  print('|---|---|---|---|');
  await _compare(
    'Get a document from the server',
    runs: 300,
    plain: () async => _parse(await raw.doc('0').get(serverOnly)),
    wrapped: () async =>
        _check(await clubs.get('0', policy: ReadPolicy.serverOnly)),
  );
  await _compare(
    'Get a document from the cache of the SDK',
    runs: 300,
    plain: () async => _parse(await raw.doc('0').get(cacheOnly)),
    wrapped: () async =>
        _check(await clubs.get('0', policy: ReadPolicy.cacheOnly)),
  );
  _check(await cached.get('0'));
  await _compare(
    'Get a document again, with `FireCache`',
    runs: 300,
    plain: () async => _parse(await raw.doc('0').get(cacheOnly)),
    wrapped: () async => _check(await cached.get('0')),
  );
  await _compare(
    'Query $_documents documents on the server',
    runs: 40,
    plain: () async => [
      for (final doc in (await sorted.get(serverOnly)).docs) _parse(doc),
    ],
    wrapped: () async =>
        _check(await typed.getList(policy: ReadPolicy.serverOnly)),
  );
  await _compare(
    'Query $_documents documents in the cache of the SDK',
    runs: 40,
    plain: () async => [
      for (final doc in (await sorted.get(cacheOnly)).docs) _parse(doc),
    ],
    wrapped: () async =>
        _check(await typed.getList(policy: ReadPolicy.cacheOnly)),
  );
  await _compare(
    'Change one field and wait for the server',
    runs: 200,
    plain: () => raw.doc('1').update({
      'members': FieldValue.increment(1),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
    wrapped: () async =>
        _check(await clubs.update('1', (f) => [f['members'].increment(1)])),
  );
  exit(0);
}

SoftDeleteCollectionRef<Club> _clubsAt(
  WonzyFire fire,
  String path, {
  FireCache? cache,
}) => SoftDeleteCollectionRef(
  fire,
  path: path,
  fromDoc: Club.fromDoc,
  toMap: (club) => club.toMap(),
  cache: cache,
);

Future<void> _fill(CollectionReference<Map<String, Object?>> raw) async {
  final batch = raw.firestore.batch();
  for (var i = 0; i < _documents; i++) {
    batch.set(raw.doc('$i'), {
      ...Club(name: 'Club $i', members: i).toMap(),
      'isDeleted': false,
      'deletedAt': null,
      'deletedBy': null,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
  await batch.commit();
}

/// What an app without this package writes: read the map, build the model.
Club _parse(DocumentSnapshot<Map<String, Object?>> doc) {
  final data = doc.data()!;
  return Club(
    id: doc.id,
    name: data['name']! as String,
    members: data['members']! as int,
  );
}

/// A failure is fast and would look like a good result.
void _check(FirestoreResult<Object?> result) {
  if (result.errorOrNull case final error?) throw StateError('$error');
}

Future<void> _compare(
  String name, {
  required int runs,
  required Future<Object?> Function() plain,
  required Future<Object?> Function() wrapped,
}) async {
  final times = (plain: <int>[], wrapped: <int>[]);
  final watch = Stopwatch()..start();
  Future<int> time(Future<Object?> Function() call) async {
    final start = watch.elapsedMicroseconds;
    await call();
    return watch.elapsedMicroseconds - start;
  }

  for (var run = -_warmUp; run < runs; run++) {
    // Taking turns gives both the same load of the computer, and changing who
    // is first gives both the same place.
    final int a;
    final int b;
    if (run.isEven) {
      a = await time(plain);
      b = await time(wrapped);
    } else {
      b = await time(wrapped);
      a = await time(plain);
    }
    if (run < 0) continue;
    times.plain.add(a);
    times.wrapped.add(b);
  }
  final (a, b) = (_median(times.plain), _median(times.wrapped));
  final change = ((b - a) / a * 100).round();
  final sign = change > 0 ? '+' : (change < 0 ? '−' : '');
  print('| $name | ${_show(a)} | ${_show(b)} | $sign${change.abs()} % |');
}

int _median(List<int> times) => (times..sort())[times.length ~/ 2];

String _show(int microseconds) => microseconds < 1000
    ? '$microseconds µs'
    : '${(microseconds / 1000).toStringAsFixed(1)} ms';
