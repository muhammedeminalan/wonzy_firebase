part of 'wonzy_fire.dart';

/// Several writes that are applied together. See [WonzyFire.runBatch].
///
/// Use it with [TypedCollection.inBatch].
final class FireBatch {
  const FireBatch._(this._fire, this._scope);

  final WonzyFire _fire;
  final WriteScope _scope;

  /// The cache of another [WonzyFire] would not hear of a write, and its
  /// database can be another one.
  WriteScope _scopeFor(WonzyFire fire) => identical(fire, _fire)
      ? _scope
      : _scope.failMisuse('The batch belongs to another WonzyFire.');
}

/// Reads and writes that depend on each other. See [WonzyFire.runTransaction].
///
/// Use it with [TypedCollection.inTransaction].
final class FireTransaction {
  const FireTransaction._(this._fire, this._scope);

  final WonzyFire _fire;
  final TransactionScope _scope;

  /// See [FireBatch._scopeFor].
  TransactionScope _scopeFor(WonzyFire fire) => identical(fire, _fire)
      ? _scope
      : _scope.failMisuse('The transaction belongs to another WonzyFire.');
}

/// The writes of a [TypedCollection] in a batch or in a transaction.
///
/// They return nothing to wait for: everything is sent at the end. An invalid
/// write throws a [FirestoreError], which becomes the result of the batch or
/// transaction. Nothing is sent then, even when the exception was caught.
base class CollectionWrites<T extends Object, F extends TypedFields> {
  const CollectionWrites._(this._collection, this._scope);

  final TypedCollection<T, F> _collection;
  final WriteScope _scope;

  /// Creates a document and returns its new id.
  String add(T value) => _scope.attempt(
    () => _scope.add(
      _collection.nativeReference,
      _collection._payloads,
      _collection._toMap(value),
    ),
  );

  /// Creates the document [id] or replaces it completely.
  ///
  /// See [TypedCollection.set].
  void set(String id, T value) => _scope.attempt(
    () => _scope.set(
      _collection.nativeReference,
      id,
      _collection._payloads,
      _collection._toMap(value),
    ),
  );

  /// Changes some fields of the document [id].
  ///
  /// When it does not exist, nothing at all is applied, and the result is
  /// [FirestoreErrorCode.notFound]. It is [FirestoreErrorCode.invalidArgument]
  /// in a transaction that has read before that the document is missing.
  void update(String id, List<FieldChange> Function(F fields) changes) =>
      _scope.attempt(
        () => _scope.update(
          _collection.nativeReference,
          id,
          _collection._payloads,
          FieldChange._toUpdate(changes(_collection._fields)),
        ),
      );

  /// Deletes the document [id] for good. This cannot be undone.
  void hardDelete(String id) =>
      _scope.hardDelete(_collection.nativeReference, id);
}

/// The writes of a [TypedSoftDeleteCollection] in a batch or in a transaction.
base mixin SoftDeleteWrites<T extends Object, F extends TypedFields>
    on CollectionWrites<T, F> {
  /// Hides the document [id] from reads and queries.
  ///
  /// See [TypedSoftDeleteCollection.softDelete].
  void softDelete(String id, {required String actorId}) => _scope.softDelete(
    _collection.nativeReference,
    id,
    _collection._payloads,
    actorId: actorId,
  );

  /// Undoes [softDelete] for the document [id].
  void restore(String id) =>
      _scope.restore(_collection.nativeReference, id, _collection._payloads);
}

final class _SoftDeleteBatchCollection<T extends Object, F extends TypedFields>
    extends CollectionWrites<T, F>
    with SoftDeleteWrites<T, F> {
  const _SoftDeleteBatchCollection(super._collection, super._scope) : super._();
}

/// A [TypedCollection] in a transaction.
base class TransactionCollection<T extends Object, F extends TypedFields>
    extends CollectionWrites<T, F> {
  const TransactionCollection._(
    super._collection,
    TransactionScope super._scope,
  ) : _transaction = _scope,
      super._();

  final TransactionScope _transaction;

  /// Reads the document [id] from the server. `null` when it does not exist.
  ///
  /// Throws a [FirestoreError] when that fails, which ends the transaction.
  Future<T?> get(String id) => _get(id, _collection._live);

  Future<T?> _get(String id, DeletedFilter? filter) => _transaction.get(
    _collection.nativeReference,
    id,
    _collection._fromDoc,
    filter: filter,
  );
}

/// A [TypedSoftDeleteCollection] in a transaction.
final class SoftDeleteTransactionCollection<
  T extends Object,
  F extends TypedFields
>
    extends TransactionCollection<T, F>
    with SoftDeleteWrites<T, F> {
  const SoftDeleteTransactionCollection._(super._collection, super._scope)
    : super._();

  /// Reads the document [id] from the server. `null` when it does not exist, or
  /// is soft deleted and [includeDeleted] is `false`.
  ///
  /// See [TransactionCollection.get].
  @override
  Future<T?> get(String id, {bool includeDeleted = false}) =>
      _get(id, includeDeleted ? null : _collection._live);
}
