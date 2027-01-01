import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_database_platform_interface/firebase_database_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_database/src/query_shape.dart' show compareKeys;
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

/// An error as the SDK throws it.
FirebaseException databaseException(String code, {String? message}) =>
    FirebaseException(
      plugin: 'firebase_database',
      code: code,
      message: message,
    );

/// The text of a rejected call on Apple platforms.
const deniedMessage =
    "Client doesn't have permission to access the desired data.";

var _apps = 0;

/// A database in memory below `firebase_database`.
///
/// Queries sort and cut as the server does, which the integration tests of the
/// example compare with the emulator. They also have the faults of the SDKs and
/// the plugins that `getPage` works around, on the platforms that have them.
final class StubDatabase extends DatabasePlatform {
  StubDatabase([this.tree = const {}]);

  /// Everything that is stored.
  Map<String, Object?> tree;

  /// What `.info/connected` says. `null` when it says nothing.
  bool? isConnected = true;

  /// Everything that was sent, such as `set rooms/a {name: A}`.
  final sent = <String>[];

  /// The modifiers of every query that was read once.
  final queries = <List<Map<String, dynamic>>>[];

  /// The answer to a write. The data changes before it, as in the SDK.
  Future<void> Function() onWrite = Future.value;

  /// Runs before a single read is answered.
  Future<void> Function() onGet = Future.value;

  /// The values that a transaction gives to its handler, one after the other.
  List<Object?> transactionValues = [null];

  /// The answer to a transaction, after its handler has run.
  Future<void> Function() onTransaction = Future.value;

  /// The handler of the last transaction, which the SDK can run again.
  TransactionHandler? lastHandler;

  /// Whether the SDK stops a transaction by itself.
  bool stopsTransactions = false;

  /// The streams that have a listener, by path.
  final watched = <String, StreamController<DatabaseEventPlatform>>{};

  /// The handle that a test uses.
  WonzyDatabase open({DatabaseConfig config = const DatabaseConfig()}) {
    DatabasePlatform.instance = this;
    return WonzyDatabase(
      FirebaseDatabase.instanceFor(app: _StubApp('app${_apps++}')),
      config: config,
    );
  }

  /// Sends the value at [path] to its listener.
  void emit(String path) =>
      watched[path]!.add(_StubEvent(StubReference(this, path).read(const [])));

  /// What is stored at [path].
  Object? at(String path) {
    Object? value = tree;
    for (final key in path.split('/')) {
      if (path.isEmpty) break;
      value = value is Map ? value[key] : null;
    }
    return value;
  }

  void _write(String path, Object? value) {
    void put(Map<String, Object?> parent, List<String> keys) {
      if (keys.length == 1) {
        value == null ? parent.remove(keys[0]) : parent[keys[0]] = value;
        return;
      }
      final child = switch (parent[keys[0]]) {
        final Map<String, Object?> child => child,
        _ => <String, Object?>{},
      };
      put(parent[keys[0]] = {...child}, keys.sublist(1));
    }

    put(tree = {...tree}, path.split('/'));
  }

  @override
  DatabasePlatform delegateFor({
    required FirebaseApp app,
    String? databaseURL,
  }) => this;

  @override
  DatabaseReferencePlatform ref([String? path]) =>
      StubReference(this, path ?? '');
}

final class _StubApp extends Fake implements FirebaseApp {
  _StubApp(this.name);

  @override
  final String name;

  @override
  FirebaseOptions get options => const FirebaseOptions(
    apiKey: '',
    appId: '',
    messagingSenderId: '',
    projectId: '',
  );
}

/// A reference and the query of everything below it.
final class StubReference extends QueryPlatform
    implements DatabaseReferencePlatform {
  StubReference(this._stub, this.path) : super(database: _stub);

  final StubDatabase _stub;

  @override
  final String path;

  @override
  String get key => path.substring(path.lastIndexOf('/') + 1);

  @override
  DatabaseReferencePlatform get ref => this;

  @override
  DatabaseReferencePlatform child(String path) =>
      StubReference(_stub, '${this.path}/$path');

  @override
  DatabaseReferencePlatform push() => child('new${_pushed++}');
  static var _pushed = 0;

  Future<void> _send(String call, Object? value, [void Function()? apply]) {
    _stub.sent.add('$call $path $value');
    apply?.call();
    return _stub.onWrite();
  }

  @override
  Future<void> set(Object? value) =>
      _send('set', value, () => _stub._write(path, value));

  @override
  Future<void> update(Map<String, Object?> value) => _send('update', value, () {
    value.forEach(
      (key, value) => _stub._write(path.isEmpty ? key : '$path/$key', value),
    );
  });

  @override
  OnDisconnectPlatform onDisconnect() => _StubOnDisconnect(_stub, this);

  @override
  Future<TransactionResultPlatform> runTransaction(
    TransactionHandler transactionHandler, {
    bool applyLocally = true,
  }) async {
    _stub.lastHandler = transactionHandler;
    Object? value;
    for (final current in _stub.transactionValues) {
      final answer = transactionHandler(current);
      if (answer.aborted) return _StubResult(snapshot: null);
      value = answer.value;
    }
    await _stub.onTransaction();
    if (_stub.stopsTransactions) return _StubResult(snapshot: null);
    _stub
      ..sent.add('transaction $path $value')
      .._write(path, value);
    return _StubResult(snapshot: StubSnapshot(this, value));
  }

  @override
  Future<DataSnapshotPlatform> get(QueryModifiers modifiers) async {
    _stub.queries.add(modifiers.toList());
    await _stub.onGet();
    return read(modifiers.toList());
  }

  @override
  Stream<DatabaseEventPlatform> observe(
    QueryModifiers modifiers,
    DatabaseEventType eventType,
  ) {
    if (path == '.info/connected') {
      return _stub.isConnected == null
          ? StreamController<DatabaseEventPlatform>().stream
          : Stream.value(_StubEvent(StubSnapshot(this, _stub.isConnected)));
    }
    _stub.queries.add(modifiers.toList());
    return (_stub.watched[path] = StreamController(
      onCancel: () => _stub.watched.remove(path),
    )).stream;
  }

  /// The data here after the [modifiers] of a query.
  StubSnapshot read(List<Map<String, dynamic>> modifiers) {
    final value = _stub.at(path);
    if (value is! Map<String, Object?> || modifiers.isEmpty) {
      return StubSnapshot(this, value);
    }
    final order = modifiers.firstWhere((m) => m['type'] == 'orderBy');
    final isByKey = order['name'] == 'orderByKey';
    Object? sortValue(String key) => switch (order['name']) {
      'orderByKey' => key,
      'orderByValue' => value[key],
      _ => _stub.at('$path/$key/${order['path']}'),
    };
    int compare(Object? value, String? key, String child) {
      if (isByKey) return compareKeys(child, value! as String);
      final byValue = _compareValues(sortValue(child), value);
      return byValue != 0 || key == null ? byValue : compareKeys(child, key);
    }

    /// Like `compare`, with the key that the SDKs take for the next one.
    int compareTo(Object? value, String? key, String child, int step) {
      final next = _nextNumber(isByKey ? value! as String : key, step);
      if (next == null) return compare(value, key, child);
      final order = isByKey
          ? compare(next, null, child)
          : compare(value, next, child);
      // The bound itself is in.
      return order == 0 ? step : order;
    }

    var keys = value.keys.toList()..sort((a, b) => compare(sortValue(b), b, a));
    for (final modifier in modifiers) {
      final name = modifier['name'];
      final key = modifier['key'] as String?;
      var bound = modifier['value'];
      if (defaultTargetPlatform == TargetPlatform.android) bound ??= 'null';
      final isWindows = defaultTargetPlatform == TargetPlatform.windows;
      keys = switch (name) {
        'startAt' => keys.where((k) => compare(bound, key, k) >= 0),
        'startAfter' when isWindows => keys.where(
          (k) => compare(bound, key, k) >= 0,
        ),
        'startAfter' => keys.where((k) => compareTo(bound, key, k, 1) > 0),
        'endAt' => keys.where((k) => compare(bound, key, k) <= 0),
        'endBefore' when isWindows => keys.where(
          (k) => compare(bound, key, k) <= 0,
        ),
        'endBefore' => keys.where((k) => compareTo(bound, key, k, -1) < 0),
        'limitToFirst' => keys.take(modifier['limit'] as int),
        'limitToLast' =>
          keys.reversed.take(modifier['limit'] as int).toList().reversed,
        _ => keys,
      }.toList();
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // The SDK takes a number with more than eleven digits for a text.
      final texts = RegExp(r'^\d{12,}$');
      keys = [
        ...keys.where((key) => !texts.hasMatch(key)),
        ...keys.where(texts.hasMatch),
      ];
    }
    return StubSnapshot(this, {for (final key in keys) key: value[key]});
  }

  @override
  Never noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// `FNextPushId.m` and `PushIdGenerator.java`: `10` comes after `9`, without a
/// thought of `09`.
String? _nextNumber(String? key, int step) {
  final isNumber = key != null && RegExp(r'^-?\d{1,10}$').hasMatch(key);
  return isNumber ? '${int.parse(key) + step}' : null;
}

int _compareValues(Object? a, Object? b) {
  int rank(Object? value) => switch (value) {
    null => 0,
    false => 1,
    true => 2,
    num() => 3,
    String() => 4,
    _ => 5,
  };
  return switch ((a, b)) {
    (final num a, final num b) => a.compareTo(b),
    (final String a, final String b) => a.compareTo(b),
    _ => rank(a).compareTo(rank(b)),
  };
}

/// Data as the SDK returns it: the maps have no type for their keys.
final class StubSnapshot extends DataSnapshotPlatform {
  StubSnapshot(DatabaseReferencePlatform ref, Object? value)
    : super(ref, {'key': ref.key, 'value': _untyped(value)});

  static Object? _untyped(Object? value) => switch (value) {
    final Map<String, Object?> map => <Object?, Object?>{
      for (final MapEntry(:key, :value) in map.entries) key: _untyped(value),
    },
    final List<Object?> list => <Object?>[...list.map(_untyped)],
    _ => value,
  };

  @override
  Iterable<DataSnapshotPlatform> get children => switch (value) {
    final Map<Object?, Object?> map => [
      for (final MapEntry(:key, :value) in map.entries)
        StubSnapshot(ref.child('$key'), value),
    ],
    final List<Object?> list => [
      for (final (index, value) in list.indexed)
        StubSnapshot(ref.child('$index'), value),
    ],
    _ => const [],
  };
}

final class _StubEvent extends DatabaseEventPlatform {
  _StubEvent(this.snapshot) : super({});

  @override
  final DataSnapshotPlatform snapshot;
}

final class _StubResult extends TransactionResultPlatform {
  _StubResult({required DataSnapshotPlatform? snapshot})
    : _snapshot = snapshot,
      super(snapshot != null);

  final DataSnapshotPlatform? _snapshot;

  @override
  DataSnapshotPlatform get snapshot => _snapshot!;
}

final class _StubOnDisconnect extends OnDisconnectPlatform {
  _StubOnDisconnect(StubDatabase stub, this._reference)
    : super(database: stub, ref: _reference);

  final StubReference _reference;

  @override
  Future<void> set(Object? value) => _reference._send('onDisconnect', value);

  @override
  Future<void> cancel() => _reference._send('cancelOnDisconnect', null);
}
