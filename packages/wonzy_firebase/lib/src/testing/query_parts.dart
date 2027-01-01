import 'dart:math' show max;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/same_value.dart';
import 'package:wonzy_firebase/src/testing/fake_values.dart';

/// A document as the device sees it.
typedef FoundDoc = ({String path, Json fields, bool isPending});

/// One field by which a query sorts. `null` is the id of the document.
typedef QueryOrder = ({List<String>? field, bool isDescending});

/// Where a query starts or ends, with one value for each order.
typedef QueryBound = ({List<Object?> values, bool isInclusive});

/// A filter cannot have a server timestamp, so this is never used.
const Object _noTime = #noTime;

/// What a query asks for.
@immutable
final class QueryParts {
  /// A query without parts returns every document at the path.
  const QueryParts(
    this.path, {
    this.isGroup = false,
    this.filters = const [],
    this.orders = const [],
    this.start,
    this.end,
    this.limit,
    this.isLimitToLast = false,
  });

  /// The path of the collection, or the name of the collections of a group.
  final String path;

  /// Whether [path] is the name of a collection group.
  final bool isGroup;

  /// As `Filter.toJson` describes them.
  final List<Map<String, Object?>> filters;

  /// The orders that the caller chose, the most important one first.
  final List<QueryOrder> orders;

  /// Where the result starts.
  final QueryBound? start;

  /// Where the result ends.
  final QueryBound? end;

  /// How many documents the result has at most.
  final int? limit;

  /// Whether [limit] keeps the last documents and not the first ones.
  final bool isLimitToLast;

  /// The same query with other parts.
  QueryParts copy({
    List<Map<String, Object?>>? filters,
    List<QueryOrder>? orders,
    QueryBound? start,
    QueryBound? end,
    int? limit,
    bool? isLimitToLast,
  }) => QueryParts(
    path,
    isGroup: isGroup,
    filters: filters ?? this.filters,
    orders: orders ?? this.orders,
    start: start ?? this.start,
    end: end ?? this.end,
    limit: limit ?? this.limit,
    isLimitToLast: isLimitToLast ?? this.isLimitToLast,
  );

  /// The documents of [all] that the query returns.
  List<FoundDoc> run(Iterable<FoundDoc> all) {
    final orders = _allOrders;
    final found = [
      for (final doc in all)
        if (_isInside(doc.path) &&
            filters.every((filter) => _passes(filter, doc)) &&
            orders.every((order) => _valueAt(order.field, doc).exists) &&
            _isWithin(doc, orders))
          doc,
    ]..sort((a, b) => _compare(a, b, orders));
    return switch (limit) {
      final limit? when found.length > limit =>
        isLimitToLast
            ? found.sublist(found.length - limit)
            : found.sublist(0, limit),
      _ => found,
    };
  }

  /// Why the SDK or the server would refuse the query, or `null`.
  ///
  /// See https://firebase.google.com/docs/firestore/query-data/queries
  String? get problem {
    // Each value of an `in` is one, and groups that are joined with "and"
    // multiply theirs.
    if (_alternativesOf(filters, isOr: false) > 30) {
      return 'a query can have 30 alternatives';
    }
    final operators = [
      for (final filter in filters) ..._leavesOf(filter),
    ].map((filter) => filter['op']).toList();
    if (operators.where((op) => op == '!=' || op == 'not-in').length > 1) {
      return 'a query can have one of != and not-in';
    }
    if (operators.contains('not-in') &&
        (operators.contains('in') ||
            operators.contains('array-contains-any') ||
            filters.any(_hasOr))) {
      return 'not-in cannot be with in, array-contains-any and or';
    }
    if (_containsIn(filters, isOr: false) > 1) {
      return 'only one condition can look into lists';
    }
    if (isLimitToLast && orders.isEmpty) return 'limitToLast needs an order';
    for (final (i, order) in orders.indexed) {
      if (orders.take(i).any((it) => _isSameField(it.field, order.field))) {
        return 'a query can sort by a field once';
      }
    }
    return null;
  }

  static Iterable<Map<String, Object?>> _leavesOf(
    Map<String, Object?> filter,
  ) => switch (filter['queries']) {
    final List<Object?> parts => parts.cast<Map<String, Object?>>().expand(
      _leavesOf,
    ),
    _ => [filter],
  };

  static bool _hasOr(Map<String, Object?> filter) =>
      switch (filter['queries']) {
        final List<Object?> parts =>
          filter['op'] == 'OR' && parts.length > 1 ||
              parts.cast<Map<String, Object?>>().any(_hasOr),
        _ => false,
      };

  /// How many conditions look into lists, in the alternative that has most.
  static int _containsIn(List<Object?> filters, {required bool isOr}) => filters
      .cast<Map<String, Object?>>()
      .map(
        (filter) => switch (filter) {
          {'queries': final List<Object?> parts, 'op': final op} => _containsIn(
            parts,
            isOr: op == 'OR',
          ),
          {'op': 'array-contains' || 'array-contains-any'} => 1,
          _ => 0,
        },
      )
      .fold(0, (all, one) => isOr ? max(all, one) : all + one);

  static int _alternativesOf(List<Object?> filters, {required bool isOr}) =>
      filters
          .cast<Map<String, Object?>>()
          .map(
            (filter) => switch (filter) {
              {'queries': final List<Object?> parts, 'op': final op} =>
                _alternativesOf(parts, isOr: op == 'OR'),
              {'op': 'in' || 'array-contains-any', 'value': final values} =>
                (values! as Iterable<Object?>).length,
              _ => 1,
            },
          )
          .fold(isOr ? 0 : 1, (all, one) => isOr ? all + one : all * one);

  bool _isInside(String document) {
    final segments = document.split('/')..removeLast();
    return isGroup ? segments.last == path : segments.join('/') == path;
  }

  bool _passes(Map<String, Object?> filter, FoundDoc doc) {
    if (filter case {
      'op': final String op,
      'queries': final List<Object?> all,
    }) {
      final parts = all.cast<Map<String, Object?>>();
      return op == 'OR'
          ? parts.any((part) => _passes(part, doc))
          : parts.every((part) => _passes(part, doc));
    }
    final field = pathOf(filter['fieldPath']!);
    final (:exists, :value) = _valueAt(field, doc);
    if (!exists) return false;
    Object? stored(Object? value) =>
        field == null ? _segmentsOf(value) : encodeValue(value, time: _noTime);
    List<Object?> operands() => [
      for (final item in filter['value']! as Iterable<Object?>) stored(item),
    ];
    bool equalsAny(Object? value) =>
        operands().any((other) => isSame(value, other));

    final op = filter['op']! as String;
    switch (op) {
      case 'in':
        return !_isNaN(value) && equalsAny(value);
      case 'not-in':
        return value != null && !operands().contains(null) && !equalsAny(value);
      case 'array-contains-any':
        return value is List<Object?> && value.any(equalsAny);
    }
    final operand = stored(filter['value']);
    return switch (op) {
      '==' => isSame(value, operand),
      '!=' => value != null && !isSame(value, operand),
      'array-contains' =>
        value is List<Object?> && value.any((item) => isSame(item, operand)),
      _ when !isComparable(value, operand) => false,
      _ when _isNaN(value) || _isNaN(operand) => false,
      '<' => compareValues(value, operand) < 0,
      '<=' => compareValues(value, operand) <= 0,
      '>' => compareValues(value, operand) > 0,
      '>=' => compareValues(value, operand) >= 0,
      _ => throw UnimplementedError('FakeFirestore does not support $op.'),
    };
  }

  static bool _isNaN(Object? value) => value is num && value.isNaN;

  static const _sortingOperators = {'<', '<=', '>', '>=', '!=', 'not-in'};

  /// The orders of the caller, and those that Firestore adds: the fields of
  /// inequality filters by name, and the id.
  List<QueryOrder> get _allOrders {
    final isDescending = orders.lastOrNull?.isDescending ?? false;
    final all = [...orders];
    void add(List<String>? field) {
      if (all.any((order) => _isSameField(order.field, field))) return;
      all.add((field: field, isDescending: isDescending));
    }

    Iterable<List<String>> sortingFields(Map<String, Object?> filter) sync* {
      if (filter['queries'] case final List<Object?> parts) {
        yield* parts.cast<Map<String, Object?>>().expand(sortingFields);
      } else if (_sortingOperators.contains(filter['op'])) {
        if (pathOf(filter['fieldPath']!) case final field?) yield field;
      }
    }

    (filters.expand(sortingFields).toList()..sort(compareValues)).forEach(add);
    add(null);
    return all;
  }

  static bool _isSameField(List<String>? a, List<String>? b) =>
      a == null || b == null ? a == b : isSame(a, b);

  int _compare(FoundDoc a, FoundDoc b, List<QueryOrder> orders) {
    for (final (:field, :isDescending) in orders) {
      final order = compareValues(
        _valueAt(field, a).value,
        _valueAt(field, b).value,
      );
      if (order != 0) return isDescending ? -order : order;
    }
    return 0;
  }

  bool _isWithin(FoundDoc doc, List<QueryOrder> orders) {
    int compareTo(QueryBound bound) {
      for (final (i, value) in bound.values.indexed) {
        final (:field, :isDescending) = orders[i];
        final order = compareValues(
          _valueAt(field, doc).value,
          field == null
              ? _segmentsOf(value)
              : encodeValue(value, time: _noTime),
        );
        if (order != 0) return isDescending ? -order : order;
      }
      return 0;
    }

    final start = this.start;
    final end = this.end;
    if (start != null) {
      final order = compareTo(start);
      if (order < 0 || order == 0 && !start.isInclusive) return false;
    }
    if (end != null) {
      final order = compareTo(end);
      if (order > 0 || order == 0 && !end.isInclusive) return false;
    }
    return true;
  }

  static ({bool exists, Object? value}) _valueAt(
    List<String>? field,
    FoundDoc doc,
  ) => field == null
      ? (exists: true, value: doc.path.split('/'))
      : readPath(doc.fields, field);

  /// The path of a document, for which [id] can be an id or a path.
  List<Object?> _segmentsOf(Object? id) => switch (id) {
    DocumentReference(:final path) => path.split('/'),
    final String id when id.contains('/') => id.split('/'),
    _ when isGroup => throw ArgumentError.value(
      id,
      'id',
      'a collection group needs the whole path of a document',
    ),
    _ => [...path.split('/'), '$id'],
  };

  /// The names that lead to [field], or `null` for the id of a document.
  static List<String>? pathOf(Object field) => switch (field) {
    FieldPath(:final components) => components,
    String() => FieldPath.fromString(field).components,
    _ => null,
  };

  List<Object?> get _all => [
    path,
    isGroup,
    filters,
    for (final order in orders) [order.field, order.isDescending],
    for (final bound in [start, end]) [bound?.values, bound?.isInclusive],
    limit,
    isLimitToLast,
  ];

  @override
  bool operator ==(Object other) =>
      other is QueryParts && sameValue(other._all, _all);

  @override
  int get hashCode =>
      Object.hash(path, isGroup, filters.length, orders.length, limit);
}
