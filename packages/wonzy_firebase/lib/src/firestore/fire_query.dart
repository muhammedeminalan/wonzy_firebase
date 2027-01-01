part of 'wonzy_fire.dart';

/// Where the documents of a query are.
@immutable
final class _Source {
  const _Source(this.fire, this.path, this.filter, {this.isGroup = false});

  final WonzyFire fire;

  /// The path of the collection, or the name of the collections of a group.
  final String path;

  /// Whether it is every collection with one name.
  final bool isGroup;

  /// `null` for a collection without soft delete.
  final DeletedFilter? filter;

  /// Makes a new query. fake_cloud_firestore lets all queries of one reference
  /// share their sort order.
  Query<Json> get query {
    final db = fire.nativeFirestore;
    final collection = isGroup ? db.collectionGroup(path) : db.collection(path);
    return filter?.apply(collection) ?? collection;
  }

  @override
  bool operator ==(Object other) =>
      other is _Source &&
      identical(other.fire, fire) &&
      other.path == path &&
      other.isGroup == isGroup &&
      other.filter == filter;

  @override
  int get hashCode => Object.hash(path, isGroup, filter);
}

/// Documents that match some conditions, as models of type [T].
///
/// Immutable: every method returns a new query. Two queries are equal when they
/// ask the same [WonzyFire] for the same documents in the same order, as models
/// of the same type. The function that makes the models is not compared.
@immutable
base class FireQuery<T extends Object, F extends TypedFields> {
  const FireQuery._(
    this._source,
    this._fields,
    this._fromDoc,
    this._payloads, {
    List<FireFilter> filters = const [],
    List<FireOrder> orders = const [],
    int? limit,
    bool isLimitToLast = false,
  }) : _filters = filters,
       _orders = orders,
       _limit = limit,
       _isLimitToLast = isLimitToLast;

  /// The same query, as a class that can do more.
  FireQuery._of(FireQuery<T, F> query)
    : this._(
        query._source,
        query._fields,
        query._fromDoc,
        query._payloads,
        filters: query._filters,
        orders: query._orders,
        limit: query._limit,
        isLimitToLast: query._isLimitToLast,
      );

  final _Source _source;
  final F _fields;
  final T Function(FireDoc doc) _fromDoc;
  final WritePayloads _payloads;
  final List<FireFilter> _filters;
  final List<FireOrder> _orders;
  final int? _limit;
  final bool _isLimitToLast;

  WonzyFire get _fire => _source.fire;

  /// Keeps documents that fulfil [filter], and every filter before it.
  ///
  /// ```dart
  /// fire.clubs.where((c) => c.memberCount.isGreaterThan(10))
  /// ```
  ///
  /// Conditions on several fields can need an index. The query then fails with
  /// [FirestoreErrorCode.failedPrecondition], which says more about it.
  @useResult
  FireQuery<T, F> where(FireFilter Function(F fields) filter) =>
      _copy(filters: [..._filters, filter(_fields)]);

  /// Sorts by [order]. A further call sorts documents that are equal so far.
  ///
  /// Documents without the field are left out.
  ///
  /// Together with a filter on another field it needs an index, see [where].
  /// In a collection with soft delete there always is such a filter.
  @useResult
  FireQuery<T, F> orderBy(FireOrder Function(F fields) order) =>
      _copy(orders: [..._orders, order(_fields)]);

  /// Returns the first [count] documents at most. Replaces an earlier limit.
  @useResult
  FireQuery<T, F> limit(int count) => _copy(limit: count, isLimitToLast: false);

  /// Returns the last [count] documents at most, in the same order. Replaces an
  /// earlier limit. Needs [orderBy].
  @useResult
  FireQuery<T, F> limitToLast(int count) =>
      _copy(limit: count, isLimitToLast: true);

  FireQuery<T, F> _copy({
    List<FireFilter>? filters,
    List<FireOrder>? orders,
    int? limit,
    bool? isLimitToLast,
  }) => FireQuery._(
    _source,
    _fields,
    _fromDoc,
    _payloads,
    filters: filters ?? _filters,
    orders: orders ?? _orders,
    limit: limit ?? _limit,
    isLimitToLast: isLimitToLast ?? _isLimitToLast,
  );

  /// Reads every document that matches. Costs a read for each, and at least
  /// one.
  ///
  /// Offline it returns what the local cache has, which can be incomplete.
  /// Without any match there, it fails with [FirestoreErrorCode.unavailable],
  /// because nobody knows whether the server has one. With a slow connection,
  /// [FirestoreErrorCode.timeout] says the same.
  ///
  /// One document that does not fit the model fails the whole list with
  /// [FirestoreErrorCode.parse] and its path.
  ///
  /// [policy] can say something else about the cache. Calls of an equal query
  /// at the same time share one read, except with [ReadPolicy.serverOnly].
  @useResult
  Future<FirestoreResult<List<T>>> getList({
    ReadPolicy policy = ReadPolicy.serverFirst,
  }) => _withNative(
    (query) => _fire._reader.getList(
      query,
      _fromDoc,
      path: _source.path,
      policy: policy,
    ),
  );

  /// Reads a part of the documents.
  ///
  /// [limit] is the size of the page, by default [FireConfig.pageSize]. For the
  /// next page, call the same query with [PageResult.next] as [after]. A cursor
  /// of another collection or another order fails with
  /// [FirestoreErrorCode.invalidArgument].
  /// Documents with equal sort values are neither lost nor repeated.
  ///
  /// Only the first page can come from the local cache. Offline, a later one
  /// fails with [FirestoreErrorCode.unavailable] or
  /// [FirestoreErrorCode.timeout].
  ///
  /// Costs a read for each document, and with [PageProbe.lookahead] one more on
  /// every page but the last. Cannot be combined with [FireQuery.limit] and
  /// [limitToLast].
  @useResult
  Future<FirestoreResult<PageResult<T>>> getPage({
    int? limit,
    PageCursor? after,
  }) {
    final orders = _ordersOfPages;
    return _copy(orders: orders)._withNative((query) {
      _checkNoLimit('getPage');
      return _fire._reader.getPage(
        query,
        _fromDoc,
        path: _source.path,
        limit: limit ?? _fire.config.pageSize,
        probe: _fire.config.pageProbe,
        order: [_source.path, ...orders].join(', '),
        after: after,
      );
    });
  }

  /// Counts the documents that match, without reading them.
  ///
  /// Costs one read for up to 1000 of them, and at least one. Needs the
  /// server: offline it fails with [FirestoreErrorCode.unavailable] or
  /// [FirestoreErrorCode.timeout]. Writes that are still queued do not count.
  @useResult
  Future<FirestoreResult<int>> count() =>
      _withNative((query) => _fire._reader.count(query, path: _source.path));

  /// Adds up the numbers in [field] of every document that matches.
  ///
  /// A document without a number there counts as 0. Costs the same as [count],
  /// and needs the server as well. With a filter, as soft delete always has
  /// one, it needs an index that includes [field].
  ///
  /// The result is a `double` also for a field with an `int`, because the SDK
  /// has no other. It is exact up to 2^53.
  ///
  /// ```dart
  /// fire.clubs.sum((c) => c.memberCount)
  /// ```
  @useResult
  Future<FirestoreResult<double>> sum(
    FieldRef<num?> Function(F fields) field,
  ) => _withNative(
    (query) => _fire._reader.sum(
      query,
      field(_fields)._dottedPath,
      path: _source.path,
    ),
  );

  /// The mean of the numbers in [field] of every document that matches.
  ///
  /// Documents without a number there are left out. With none left, the result
  /// is `null`. Costs the same as [count], and needs the server and the same
  /// index as [sum].
  @useResult
  Future<FirestoreResult<double?>> average(
    FieldRef<num?> Function(F fields) field,
  ) => _withNative(
    (query) => _fire._reader.average(
      query,
      field(_fields)._dottedPath,
      path: _source.path,
    ),
  );

  /// The orders, and those that Firestore adds itself.
  ///
  /// For a filter such as `isGreaterThan`, Firestore also sorts by its field.
  /// The SDK does not know that when it starts after a document, and would go
  /// on at the wrong place.
  List<FireOrder> get _ordersOfPages {
    final orders = [..._orders];
    final sorting = [
      for (final filter in _filters)
        for (final condition in filter._conditions)
          if (condition._operator.isSorting &&
              condition._field._segments != null)
            condition._field,
    ]..sort(FieldRef._byName);
    for (final field in sorting) {
      if (orders.any((order) => order._field._isSameAs(field))) continue;
      orders.add(
        FireOrder._(
          field,
          isDescending: _orders.lastOrNull?._isDescending ?? false,
        ),
      );
    }
    return orders;
  }

  /// Returns the documents that match now, and again after every change.
  ///
  /// A failure is an event. After one of the server, such as
  /// [FirestoreErrorCode.permissionDenied], no other event follows: listen
  /// again to try again. The first event has what the local cache knows. When
  /// that is nothing and the server does not answer within two seconds, it is
  /// [FirestoreErrorCode.unavailable], and the answer follows when it comes.
  ///
  /// Costs a read for each document at the start and for each change. Nothing
  /// is read before somebody listens. Every listener counts, unless the SDK
  /// already listens to an equal query.
  @useResult
  Stream<FirestoreResult<List<T>>> watchList() {
    try {
      return _fire._watcher.watchList(
        nativeQuery,
        _fromDoc,
        path: _source.path,
      );
    } on Object catch (error, stackTrace) {
      return Stream.value(_fire._guard.failure(error, stackTrace));
    }
  }

  /// Returns a list that hears about changes, as [watchList] does, and grows
  /// page by page.
  ///
  /// [pageSize] is the size of a page, by default [FireConfig.pageSize]. See
  /// [LivePages] for what it costs. Cannot be combined with [FireQuery.limit]
  /// and [limitToLast].
  ///
  /// Nothing is read before somebody listens. Keep the result, for example in
  /// the state of a widget: it knows how many pages are loaded.
  LivePages<T> watchPages({int? pageSize}) {
    final size = pageSize ?? _fire.config.pageSize;
    return LivePages(
      (limit) {
        try {
          _checkNoLimit('watchPages');
          return _fire._watcher.watchPages(
            nativeQuery,
            _fromDoc,
            path: _source.path,
            limit: limit,
            probe: _fire.config.pageProbe,
          );
        } on Object catch (error, stackTrace) {
          return Stream.value(_fire._guard.failure(error, stackTrace));
        }
      },
      pageSize: size,
      timeout: _fire.config.readTimeout,
    );
  }

  void _checkNoLimit(String method) {
    if (_limit == null) return;
    throw FirestoreError(
      FirestoreErrorCode.invalidArgument,
      message: '$method sets the limit itself. Remove yours.',
    );
  }

  /// Makes the same [changes] to every document that matches.
  ///
  /// ```dart
  /// final result = await fire.clubs
  ///     .where((c) => c.city.isEqualTo('Izmir'))
  ///     .updateAll((c) => [c.region.set('Aegean')]);
  /// ```
  ///
  /// It first finds the documents on the server, 500 at a time, and then writes
  /// them in batches of 500. So each one is written once, even when it does not
  /// match any more afterwards. Costs a read and a write for each.
  ///
  /// This is not one transaction. A document that somebody adds or changes
  /// meanwhile can be missed, or changed although it does not match any more.
  /// When a batch fails, those before it stay, and
  /// [FirestoreError.writtenCount] says how many documents they had. One
  /// document that is deleted meanwhile fails its batch with
  /// [FirestoreErrorCode.notFound].
  ///
  /// Offline it fails with [FirestoreErrorCode.unavailable] or
  /// [FirestoreErrorCode.timeout] and writes nothing. When the connection is
  /// lost later, the rest is queued, as [BulkReceipt.status] says.
  ///
  /// The app has to stay open until it is done. For many thousand documents use
  /// a server instead.
  @useResult
  Future<FirestoreResult<BulkReceipt>> updateAll(
    List<FieldChange> Function(F fields) changes,
  ) => _writeAll(() {
    final update = FieldChange._toUpdate(changes(_fields));
    _payloads.update(update); // Throws when it cannot be right.
    return (batch, collection, id) =>
        batch.update(collection, id, _payloads, update);
  });

  /// Deletes every document that matches for good. This cannot be undone.
  ///
  /// Without a condition these are all documents of the collection. With soft
  /// delete the query does not find those in the trash, and those without the
  /// field `isDeleted`: `collection.includeDeleted().hardDeleteAll()` finds
  /// them all. Documents in collections below the deleted ones stay.
  ///
  /// It works and fails as [updateAll] does, and a document that somebody else
  /// deletes meanwhile is fine.
  @useResult
  Future<FirestoreResult<BulkReceipt>> hardDeleteAll() => _writeAll(
    () =>
        (batch, collection, id) => batch.hardDelete(collection, id),
  );

  Future<FirestoreResult<BulkReceipt>> _writeAll(
    BulkWrite Function() build,
  ) async {
    late final BulkWrite write;
    final documents = await _copy(orders: _ordersOfPages)._withNative((query) {
      write = build();
      return _fire._reader.references(
        query,
        path: _source.path,
        isLimited: _limit != null,
      );
    });
    return switch (documents) {
      FireSuccess(:final data) => _fire._bulk.run(data, write),
      FireFailure(:final error) => FireFailure(error),
    };
  }

  /// The query of the SDK, for everything that this package does not cover.
  ///
  /// It has every condition, also the one that hides soft deleted documents.
  /// Throws a [FirestoreError] when a condition cannot be right.
  Query<Map<String, Object?>> get nativeQuery {
    try {
      var query = _source.query;
      final composites = <Filter>[];
      for (final filter in _filters) {
        switch (filter) {
          case _Condition():
            query = filter._applyTo(query);
          case _Composite():
            composites.add(filter._toNative());
        }
      }
      if (composites.isNotEmpty) {
        // In one call: cloud_firestore before 7.1.0 only keeps the last one.
        query = query.where(composites.reduce(Filter.and));
      }
      for (final order in _orders) {
        query = order._applyTo(query);
      }
      query = _Bound.applyAll(_orders, query);
      if (_limit case final limit?) {
        if (limit < 1) throw AssertionError('The limit is $limit.');
        query = _isLimitToLast ? query.limitToLast(limit) : query.limit(limit);
      }
      return query;
      // The SDK checks most combinations with asserts.
      // ignore: avoid_catching_errors
    } on AssertionError catch (error) {
      throw FirestoreError(
        FirestoreErrorCode.invalidArgument,
        message: '${error.message}',
        cause: error,
      );
    }
  }

  Future<FirestoreResult<R>> _withNative<R>(
    Future<FirestoreResult<R>> Function(Query<Json> query) read,
  ) async {
    try {
      return await read(nativeQuery);
    } on Object catch (error, stackTrace) {
      return _fire._guard.failure(error, stackTrace);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is FireQuery<T, F> &&
      other.runtimeType == runtimeType &&
      other._source == _source &&
      other._limit == _limit &&
      other._isLimitToLast == _isLimitToLast &&
      listEquals(other._filters, _filters) &&
      listEquals(other._orders, _orders);

  @override
  int get hashCode => Object.hash(
    _source,
    _limit,
    Object.hashAll(_filters),
    Object.hashAll(_orders),
  );
}
