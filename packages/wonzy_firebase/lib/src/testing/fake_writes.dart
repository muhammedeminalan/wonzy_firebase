part of 'fake_firestore.dart';

/// A change of one document.
///
/// It returns the fields after it, or `null` when there is no document
/// any more. The time takes the place of a server timestamp.
typedef _Change = ({
  String path,
  bool isUpdate,
  Json? Function(Json? before, Object time) apply,
});

_Change _set(
  DocumentReference<Object?> ref,
  Object? data,
  SetOptions? options,
) {
  if (options != null) {
    throw UnimplementedError('FakeFirestore does not support SetOptions.');
  }
  // The caller may change its map before the write is sent.
  final fields = copyOf(data)! as Map<Object?, Object?>;
  return (
    path: ref.path,
    isUpdate: false,
    apply: (_, time) => encodeFields(fields, time: time),
  );
}

_Change _update(DocumentReference<Object?> ref, Map<Object, Object?> data) {
  final changes = [
    for (final MapEntry(:key, :value) in data.entries)
      (path: QueryParts.pathOf(key)!, value: copyOf(value)),
  ];
  return (
    path: ref.path,
    isUpdate: true,
    apply: (before, time) => changes.fold<Json>(
      before!,
      (fields, change) => writePath(
        fields,
        change.path,
        (old) => switch (change.value) {
          final FieldValue value => applyFieldValue(value, old, time: time),
          final value => encodeValue(value, time: time),
        },
      ),
    ),
  );
}

_Change _delete(DocumentReference<Object?> ref) =>
    (path: ref.path, isUpdate: false, apply: (_, _) => null);

/// Changes that the server has not answered.
final class _Write {
  _Write(this.changes, this.time);

  final List<_Change> changes;

  /// When the device wrote.
  final Timestamp time;

  final settled = Completer<void>();
}

final class _FakeBatch implements WriteBatch {
  _FakeBatch(this._db);

  final FakeFirestore _db;
  final _changes = <_Change>[];

  @override
  void set<T>(DocumentReference<T> document, T data, [SetOptions? options]) =>
      _changes.add(_set(document, data, options));

  @override
  void update<T>(DocumentReference<T> document, T data) =>
      _changes.add(_update(document, data! as Map<Object, Object?>));

  @override
  void delete(DocumentReference<Object?> document) =>
      _changes.add(_delete(document));

  @override
  Future<void> commit() async => _db._write(_changes);

  @override
  dynamic noSuchMethod(Invocation invocation) => _unsupported(invocation);
}

final class _FakeTransaction implements Transaction {
  _FakeTransaction(this._db);

  final FakeFirestore _db;
  final _changes = <_Change>[];

  /// What the server had when the transaction read it.
  final _reads = <String, Json?>{};

  /// The SDK refuses this itself, because it cannot tell the server that there
  /// was no document.
  void _check() {
    final written = <String>{};
    for (final (:path, :isUpdate, apply: _) in _changes) {
      if (!written.add(path) || !isUpdate) continue;
      if (_reads.containsKey(path) && _reads[path] == null) {
        throw _exception(FirestoreErrorCode.invalidArgument, path);
      }
    }
  }

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> documentReference,
  ) async {
    final path = documentReference.path;
    if (!_db._isOnline) throw _exception(FirestoreErrorCode.unavailable);
    await _db._ask(FakeRequest(FakeRequestKind.get, path));
    final fields = _reads[path] = _db._server[path];
    return _FakeSnapshot(_db, path, fields) as DocumentSnapshot<T>;
  }

  @override
  Transaction set<T>(
    DocumentReference<T> documentReference,
    T data, [
    SetOptions? options,
  ]) => this.._changes.add(_set(documentReference, data, options));

  @override
  Transaction update(
    DocumentReference<Object?> documentReference,
    Map<Object, Object?> data,
  ) => this.._changes.add(_update(documentReference, data));

  @override
  Transaction delete(DocumentReference<Object?> documentReference) =>
      this.._changes.add(_delete(documentReference));

  @override
  dynamic noSuchMethod(Invocation invocation) => _unsupported(invocation);
}
