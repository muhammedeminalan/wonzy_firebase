part of 'wonzy_database.dart';

/// Children of a list, sorted by one thing, usually with bounds or a limit.
///
/// Comes from [DatabaseListRef.orderByChild], [DatabaseListRef.orderByKey] or
/// [DatabaseListRef.orderByValue]. A bound that the database cannot compare to,
/// or two that exclude each other, make every call fail with
/// [DatabaseErrorCode.invalidArgument].
base class DatabaseQuery<T extends Object> {
  DatabaseQuery._(this._db, this.path, this._fromNode, this._shape);

  final WonzyDatabase _db;

  /// The full path of the list, such as `rooms/a/messages`.
  final String path;

  final T Function(DatabaseNode node) _fromNode;
  final QueryShape _shape;

  DatabaseReference get _reference => _db.nativeDatabase.ref(path);

  /// The query of the SDK, for everything that this package does not cover,
  /// such as events for single children or `keepSynced`.
  ///
  /// It has the faults of the SDK, which the calls here do not have: see
  /// `startAfter` of [DatabaseListRef.orderByKey].
  ///
  /// Throws a [DatabaseError] when the query is not possible.
  Query get nativeQuery {
    _shape.check(path);
    return _shape.from(_reference);
  }

  /// What the calls of this class ask for. [QueryShape.trim] has to follow.
  Query get _query {
    _shape.check(path);
    return _shape.inclusive.from(_reference);
  }

  /// Reads the children once. An empty list when there are none.
  ///
  /// Downloads all of them with everything below, so give the query a limit, or
  /// use [getPage]. When one does not fit the model, the whole call fails with
  /// [DatabaseErrorCode.parse] and the path of that child. So it does, with the
  /// path of the list, when there is one value and not a list.
  ///
  /// Offline it fails with [DatabaseErrorCode.unavailable], unless something
  /// watches this list.
  ///
  /// With `setPersistenceEnabled(true)` it can return what is on the device,
  /// which can be old or a part of the list: offline, **when the Rules reject
  /// the read**, and on Android also when the server needs more than three
  /// seconds. The SDK does not say that it did, so this cannot either.
  @useResult
  Future<DatabaseResult<List<T>>> getList() => _db._guard.run(
    path,
    () async => [
      for (final node in _shape.trim(await _read(_query))) _parse(node),
    ],
  );

  /// Reads one page of the list. Give [PageResult.next] of a page as [after] to
  /// get the one that follows.
  ///
  /// [limit] is the number of children, [DatabaseConfig.pageSize] by default.
  /// The server has one direction only; with [isDescending] the pages go from
  /// the end of the list to its start, for example to show new messages first.
  ///
  /// No child is lost or repeated when many of them have the same value: the
  /// cursor has the key as well. A child that changes its place between two
  /// pages can come twice or not at all.
  ///
  /// Costs the children of the page and one more, which says whether there is
  /// another page. After the first page also the last child of the page before.
  /// On Android the children without the field of
  /// [DatabaseListRef.orderByChild] are downloaded again for every page of
  /// them.
  ///
  /// [PageResult.isFromCache] says only that there was no connection. `false`
  /// does not prove that the server has sent the page: with
  /// `setPersistenceEnabled(true)` it can be what is on the device, as
  /// [getList] says.
  ///
  /// Fails with [DatabaseErrorCode.invalidArgument] when the query has a limit
  /// of its own, or [after] is from another query, and with
  /// [DatabaseErrorCode.parse] when the last child is sorted by a map or a
  /// list, after which no page can start.
  @useResult
  Future<DatabaseResult<PageResult<T>>> getPage({
    int? limit,
    PageCursor? after,
    bool isDescending = false,
  }) => _db._guard.run(path, () async {
    final window = _window(
      limit ?? _db.config.pageSize,
      after,
      isDescending: isDescending,
    );
    final (nodes, next) = window.split(await _read(window.query));
    return PageResult(
      items: [for (final node in nodes) _parse(node)],
      next: next,
      isFromCache: !await _db._guard.isConnected(),
    );
  });

  /// The children now and after every change, in the order of the query.
  ///
  /// A problem is a [FireFailure] event, never an error of the stream. When a
  /// child does not fit the model, the event is a failure with its path, and
  /// the stream goes on. When the server rejects the query, the stream ends
  /// after the failure: listen again when the user has the permission.
  ///
  /// A write of this device comes at once, before the server has confirmed it.
  /// When it is rejected, the next event is without it.
  ///
  /// Without a connection and without data nothing comes, so after
  /// [DatabaseConfig.readTimeout] there is one failure, and the stream goes on
  /// waiting.
  ///
  /// Every event has the whole list, but only changes are downloaded.
  @useResult
  Stream<DatabaseResult<List<T>>> watchList() => _db._guard.watch(
    path,
    () => _query,
    (snapshot) => [
      for (final node in _shape.trim(_nodesOf(snapshot))) _parse(node),
    ],
  );

  Future<List<DatabaseNode>> _read(Query query) => _db._guard.read(
    path,
    () async => _nodesOf(await query.get()),
    deniedHint: _deniedHint,
  );

  /// Apple platforms report a missing index as a rejected read.
  String? get _deniedHint {
    final field = switch (_shape.order) {
      QueryOrder.key => null,
      QueryOrder.value => '.value',
      QueryOrder.child => _shape.child,
    };
    final isApple = switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => !kIsWeb,
      _ => false,
    };
    return isApple && field != null
        ? 'A missing ".indexOn": "$field" in the Rules looks the same here.'
        : null;
  }

  List<DatabaseNode> _nodesOf(DataSnapshot snapshot) {
    final value = snapshot.value;
    if (value != null && value is! Map && value is! List) {
      throw DatabaseError(
        DatabaseErrorCode.parse,
        message: 'There is one value here, not a list of children.',
        path: path,
      );
    }
    return [
      for (final child in snapshot.children)
        if ((child.key, decodeValue(child.value)) case (
          final key?,
          final value?,
        ))
          DatabaseNode(key: key, path: '$path/$key', value: value),
    ];
  }

  T _parse(DatabaseNode node) => _parseNode(_fromNode, node);

  _Window _window(int limit, PageCursor? after, {required bool isDescending}) {
    Never fail(String message) => throw DatabaseError(
      DatabaseErrorCode.invalidArgument,
      message: message,
      path: path,
    );

    _shape.check(path);
    if (_shape.limitToFirst != null || _shape.limitToLast != null) {
      fail('The pages of a query need it without a limit.');
    }
    if (limit < 1) fail('The limit of a page must be positive.');
    final cursor = switch (after) {
      null => null,
      DatabaseCursor()
          when after.path == path &&
              after.shape == _shape &&
              after.isDescending == isDescending =>
        after,
      _ => fail('The cursor is from another query.'),
    };
    return _Window(
      _shape,
      path,
      _reference,
      limit,
      cursor,
      isDescending: isDescending,
    );
  }
}

T _parseNode<T>(T Function(DatabaseNode node) fromNode, DatabaseNode node) {
  try {
    return fromNode(node);
  } on Object catch (error, stackTrace) {
    throw DatabaseError(
      DatabaseErrorCode.parse,
      message: describe(error),
      path: node.path,
      cause: error,
      stackTrace: stackTrace,
    );
  }
}

/// One page: what to ask the SDK for, and what to make of the answer.
///
/// A cursor is a value and a key. The child of the cursor is asked for again,
/// and dropped here, for the reason of [QueryShape.inclusive].
///
/// Android makes the text "null" of the value `null` (`QueryBuilder.kt` of
/// firebase_database 13.2.0), and would go on among the texts. There the
/// children without a value are read from the first one again.
final class _Window {
  _Window(
    this._shape,
    this._path,
    this._reference,
    this._limit,
    this._after, {
    required this.isDescending,
  });

  final QueryShape _shape;
  final String _path;
  final DatabaseReference _reference;
  final DatabaseCursor? _after;
  final int _limit;
  final bool isDescending;

  late final bool _startsOver =
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      _after != null &&
      _after.value == null;

  /// How many children [query] asks for: the page, one more to see whether it
  /// is the last, and those that are dropped at its start.
  late final int _count =
      _limit +
      1 +
      switch (_after) {
        null => _boundAt(isStart: true) == null ? 0 : 1,
        final after => _startsOver ? after.seen : 1,
      };

  /// The `startAfter` or `endBefore` where the pages start or end.
  Object? _boundAt({required bool isStart}) =>
      isStart == isDescending ? _shape.endBefore : _shape.startAfter;

  /// The query of the SDK. [_after] takes the place of the start, or of the
  /// end when the pages go backwards.
  Query get query {
    final after = _after;
    final shape = _shape.inclusive;
    final ordered = shape.ordered(_reference);
    final key = _shape.order == QueryOrder.key ? null : after?.key;
    final bounded = switch (isDescending) {
      _ when after == null => shape.from(_reference),
      // What has no value comes before `false`.
      true when _startsOver => ordered.endBefore(false),
      false when _startsOver => shape.ended(ordered),
      true => shape.started(ordered).endAt(after.value, key: key),
      false => shape.ended(ordered).startAt(after.value, key: key),
    };
    return isDescending
        ? bounded.limitToLast(_count)
        : bounded.limitToFirst(_count);
  }

  /// The children of the page out of [found], which is what [query] returned,
  /// and the cursor after them unless they are the last.
  (List<DatabaseNode>, DatabaseCursor?) split(List<DatabaseNode> found) {
    final sorted = _asOnServer(found);
    final all = isDescending ? sorted.reversed.toList() : sorted;
    final rest = [
      for (final node in all)
        if (!_isPassed(node)) node,
    ];
    final nodes = [
      for (final node in rest)
        if (!_shape.isExcluded(node)) node,
    ];
    if (nodes.length > _limit) {
      final page = nodes.sublist(0, _limit);
      return (page, _cursorAfter(page.last, all));
    }
    // More children than expected were dropped at the start, so there can be
    // others. Not when the last one is dropped for the bound at the end.
    final end = _boundAt(isStart: false);
    final isLast =
        all.length < _count ||
        (end != null && _shape.sortValueOf(all.last) == end);
    return (nodes, isLast ? null : _cursorAfter(rest.lastOrNull, all));
  }

  /// [found] in the order of the server, which the next page goes on with.
  ///
  /// The SDKs of phones take numbers of more than eleven digits for texts, and
  /// return `7` before `000000000002` (`tryParseString` of `FUtilities.m`).
  List<DatabaseNode> _asOnServer(List<DatabaseNode> found) {
    final places = {for (final (index, node) in found.indexed) node: index};
    return [...found]..sort(
      (a, b) =>
          _shape.order == QueryOrder.key ||
              _shape.sortValueOf(a) == _shape.sortValueOf(b)
          ? compareKeys(a.key, b.key)
          : places[a]!.compareTo(places[b]!),
    );
  }

  /// Whether [node] was on an earlier page.
  bool _isPassed(DatabaseNode node) {
    final after = _after;
    if (after == null || _shape.sortValueOf(node) != after.value) return false;
    final order = compareKeys(node.key, after.key);
    return isDescending ? order >= 0 : order <= 0;
  }

  /// The cursor after [last], or the same one when it is `null`, because all
  /// that came was on an earlier page.
  DatabaseCursor _cursorAfter(DatabaseNode? last, List<DatabaseNode> all) {
    final value = last == null ? _after?.value : _shape.sortValueOf(last);
    if (value is Map || value is List) {
      throw DatabaseError(
        DatabaseErrorCode.parse,
        message: 'No page can start after a child that is sorted by a map.',
        path: last?.path,
      );
    }
    return DatabaseCursor(
      path: _path,
      shape: _shape,
      isDescending: isDescending,
      value: value,
      key: last?.key ?? _after!.key,
      seen: all
          .take(last == null ? all.length : all.indexOf(last) + 1)
          .where((node) => _shape.sortValueOf(node) == null)
          .length,
    );
  }
}
