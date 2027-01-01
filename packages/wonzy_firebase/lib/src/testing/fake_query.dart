// The classes of the SDK are sealed, so that it can add members. Here every
// member that is missing throws an UnimplementedError.
// ignore_for_file: subtype_of_sealed_class

part of 'fake_firestore.dart';

base class _FakeQuery implements Query<Json> {
  _FakeQuery(this.firestore, this._parts);

  @override
  final FakeFirestore firestore;
  final QueryParts _parts;

  _FakeQuery _with(QueryParts parts) => _FakeQuery(firestore, parts);

  @override
  Query<Json> where(
    Object fieldOrFilter, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) {
    final conditions = <String, Object?>{
      '==': ?isEqualTo,
      '!=': ?isNotEqualTo,
      '<': ?isLessThan,
      '<=': ?isLessThanOrEqualTo,
      '>': ?isGreaterThan,
      '>=': ?isGreaterThanOrEqualTo,
      'array-contains': ?arrayContains,
      'array-contains-any': ?arrayContainsAny,
      'in': ?whereIn,
      'not-in': ?whereNotIn,
      if (isNull != null) isNull ? '==' : '!=': null,
    };
    return _with(
      _parts.copy(
        filters: [
          ..._parts.filters,
          if (fieldOrFilter is Filter)
            fieldOrFilter.toJson()
          else
            for (final MapEntry(key: op, :value) in conditions.entries)
              {'fieldPath': fieldOrFilter, 'op': op, 'value': value},
        ],
      ),
    );
  }

  @override
  Query<Json> orderBy(Object field, {bool descending = false}) => _with(
    _parts.copy(
      orders: [
        ..._parts.orders,
        (field: QueryParts.pathOf(field), isDescending: descending),
      ],
    ),
  );

  @override
  Query<Json> limit(int limit) =>
      _with(_parts.copy(limit: limit, isLimitToLast: false));

  @override
  Query<Json> limitToLast(int limit) =>
      _with(_parts.copy(limit: limit, isLimitToLast: true));

  @override
  Query<Json> startAt(Iterable<Object?> values) =>
      _with(_parts.copy(start: (values: values.toList(), isInclusive: true)));

  @override
  Query<Json> startAfter(Iterable<Object?> values) =>
      _with(_parts.copy(start: (values: values.toList(), isInclusive: false)));

  @override
  Query<Json> endAt(Iterable<Object?> values) =>
      _with(_parts.copy(end: (values: values.toList(), isInclusive: true)));

  @override
  Query<Json> endBefore(Iterable<Object?> values) =>
      _with(_parts.copy(end: (values: values.toList(), isInclusive: false)));

  /// As the SDK does, this only knows the orders of the caller, and adds the
  /// id.
  @override
  Query<Json> startAfterDocument(DocumentSnapshot<Object?> document) {
    final orders = [
      ..._parts.orders,
      if (!_parts.orders.any((order) => order.field == null))
        (
          field: null,
          isDescending: _parts.orders.lastOrNull?.isDescending ?? false,
        ),
    ];
    // Not the stored fields: a server time that is not set yet is a guess.
    final fields = (document as _FakeSnapshot).data()!;
    return _with(
      _parts.copy(
        orders: orders,
        start: (
          values: [
            for (final (:field, isDescending: _) in orders)
              if (field == null)
                document.reference.path
              else
                readPath(fields, field).value,
          ],
          isInclusive: false,
        ),
      ),
    );
  }

  _FakeQuerySnapshot _read({
    required bool isFromCache,
    ServerTimestampBehavior times = ServerTimestampBehavior.none,
  }) {
    final docs = _parts.run(firestore._view(isFromCache: isFromCache));
    if (!isFromCache) firestore._remember(_parts);
    return _FakeQuerySnapshot([
      for (final doc in docs)
        _FakeQueryDocument(
          firestore,
          doc,
          isFromCache: isFromCache,
          times: times,
        ),
    ], isFromCache: isFromCache);
  }

  @override
  Future<QuerySnapshot<Json>> get([GetOptions? options]) async {
    if (_problem case final problem?) throw problem;
    return firestore._get(_ask, options, _read);
  }

  FirebaseException? get _problem => switch (_parts.problem) {
    final problem? => _exception(FirestoreErrorCode.invalidArgument, problem),
    null => null,
  };

  Future<void> _ask() =>
      firestore._ask(FakeRequest(FakeRequestKind.list, _parts.path));

  @override
  Stream<QuerySnapshot<Json>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => switch (_problem) {
    final problem? => Stream.error(problem),
    null => firestore._listen<QuerySnapshot<Json>, _FakeQuerySnapshot>(
      _ask,
      _read,
      isNews: (before, after) =>
          (after.._before = before).docChanges.isNotEmpty ||
          includeMetadataChanges && after._hasOtherMetadata(before),
      isKnown: (snapshot) => snapshot.docs.isNotEmpty,
    ),
  };

  @override
  AggregateQuery count() => _FakeAggregateQuery(this);

  @override
  AggregateQuery aggregate(
    AggregateField aggregateField1, [
    AggregateField? aggregateField2,
    AggregateField? aggregateField3,
    AggregateField? aggregateField4,
    AggregateField? aggregateField5,
    AggregateField? aggregateField6,
    AggregateField? aggregateField7,
    AggregateField? aggregateField8,
    AggregateField? aggregateField9,
    AggregateField? aggregateField10,
    AggregateField? aggregateField11,
    AggregateField? aggregateField12,
    AggregateField? aggregateField13,
    AggregateField? aggregateField14,
    AggregateField? aggregateField15,
    AggregateField? aggregateField16,
    AggregateField? aggregateField17,
    AggregateField? aggregateField18,
    AggregateField? aggregateField19,
    AggregateField? aggregateField20,
    AggregateField? aggregateField21,
    AggregateField? aggregateField22,
    AggregateField? aggregateField23,
    AggregateField? aggregateField24,
    AggregateField? aggregateField25,
    AggregateField? aggregateField26,
    AggregateField? aggregateField27,
    AggregateField? aggregateField28,
    AggregateField? aggregateField29,
    AggregateField? aggregateField30,
  ]) => aggregateField2 == null
      ? _FakeAggregateQuery(this)
      // The server would leave out documents that miss one of the fields.
      : throw UnimplementedError(
          'FakeFirestore does not support several aggregates in one query.',
        );

  @override
  bool operator ==(Object other) =>
      other is _FakeQuery &&
      identical(other.firestore, firestore) &&
      other._parts == _parts;

  @override
  int get hashCode => _parts.hashCode;

  @override
  dynamic noSuchMethod(Invocation invocation) => _unsupported(invocation);
}

/// Calculates whatever the snapshot is asked for.
final class _FakeAggregateQuery implements AggregateQuery {
  _FakeAggregateQuery(this.query);

  @override
  final _FakeQuery query;

  @override
  Future<AggregateQuerySnapshot> get({
    AggregateSource source = AggregateSource.server,
  }) async {
    final db = query.firestore;
    if (query._problem case final problem?) throw problem;
    if (!db._isOnline) throw _exception(FirestoreErrorCode.unavailable);
    await query._ask();
    return _FakeAggregate(
      query,
      query._parts.run(
        db._server.entries.map(
          (entry) => (path: entry.key, fields: entry.value, isPending: false),
        ),
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => _unsupported(invocation);
}

final class _FakeAggregate implements AggregateQuerySnapshot {
  _FakeAggregate(this.query, this._found);

  @override
  final _FakeQuery query;
  final List<FoundDoc> _found;

  /// The numbers in [field]. Everything else is left out.
  List<num> _numbers(String field) => [
    for (final doc in _found)
      if (readPath(doc.fields, field.split('.')).value case final num number)
        number,
  ];

  static num _add(num a, num b) => a + b;

  @override
  int get count => _found.length;

  @override
  double? getSum(String field) => _numbers(field).fold<num>(0, _add).toDouble();

  @override
  double? getAverage(String field) {
    final numbers = _numbers(field);
    return numbers.isEmpty ? null : numbers.reduce(_add) / numbers.length;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => _unsupported(invocation);
}
