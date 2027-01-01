part of 'wonzy_fire.dart';

/// Documents of a collection with soft delete that are not deleted.
///
/// A [TypedSoftDeleteCollection] is one itself.
final class SoftDeleteQuery<T extends Object, F extends TypedFields>
    extends FireQuery<T, F>
    with _LiveDocuments<T, F> {
  SoftDeleteQuery._(super.query) : super._of();
}

base mixin _LiveDocuments<T extends Object, F extends TypedFields>
    on FireQuery<T, F> {
  @override
  @useResult
  SoftDeleteQuery<T, F> where(FireFilter Function(F fields) filter) =>
      SoftDeleteQuery._(super.where(filter));

  @override
  @useResult
  SoftDeleteQuery<T, F> orderBy(FireOrder Function(F fields) order) =>
      SoftDeleteQuery._(super.orderBy(order));

  @override
  @useResult
  SoftDeleteQuery<T, F> limit(int count) =>
      SoftDeleteQuery._(super.limit(count));

  @override
  @useResult
  SoftDeleteQuery<T, F> limitToLast(int count) =>
      SoftDeleteQuery._(super.limitToLast(count));

  /// Hides every document that matches from reads and queries.
  ///
  /// [actorId] is the user who deletes them. An empty one fails with
  /// [FirestoreErrorCode.invalidArgument].
  ///
  /// It works and fails as [updateAll] does.
  @useResult
  Future<FirestoreResult<BulkReceipt>> softDeleteAll({
    required String actorId,
  }) => _writeAll(() {
    _payloads.softDelete(actorId: actorId); // Throws when it cannot be right.
    return (batch, collection, id) =>
        batch.softDelete(collection, id, _payloads, actorId: actorId);
  });
}

/// The soft deleted documents of a collection, for example for a trash can.
///
/// See [TypedSoftDeleteCollection.onlyDeleted].
final class DeletedQuery<T extends Object, F extends TypedFields>
    extends FireQuery<T, F> {
  DeletedQuery._(super.query) : super._of();

  @override
  @useResult
  DeletedQuery<T, F> where(FireFilter Function(F fields) filter) =>
      DeletedQuery._(super.where(filter));

  @override
  @useResult
  DeletedQuery<T, F> orderBy(FireOrder Function(F fields) order) =>
      DeletedQuery._(super.orderBy(order));

  @override
  @useResult
  DeletedQuery<T, F> limit(int count) => DeletedQuery._(super.limit(count));

  @override
  @useResult
  DeletedQuery<T, F> limitToLast(int count) =>
      DeletedQuery._(super.limitToLast(count));

  /// Undoes the soft delete of every document that matches.
  ///
  /// It works and fails as [updateAll] does.
  @useResult
  Future<FirestoreResult<BulkReceipt>> restoreAll() => _writeAll(
    () =>
        (batch, collection, id) => batch.restore(collection, id, _payloads),
  );
}
