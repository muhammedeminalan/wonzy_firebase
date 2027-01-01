part of 'wonzy_fire.dart';

/// The fields of a model, for filters, sorting and changes.
///
/// The generator writes a subclass for every model. Without it, use
/// [DocFields].
@immutable
abstract base class TypedFields {
  /// Lets generated code extend this class.
  const TypedFields();

  /// The id of the document.
  ///
  /// It can be filtered and sorted by, but not changed.
  FieldRef<String> get documentId => const FieldRef._id();
}

/// Fields by name, for a model without generated code.
///
/// ```dart
/// clubs.where((f) => f['address.city'].isEqualTo('Izmir'))
/// ```
final class DocFields extends TypedFields {
  /// Creates the accessor.
  const DocFields();

  /// The field at [path]. A dot goes into a map.
  ///
  /// For a name that contains a dot itself, use [FieldRef.new].
  AnyFieldRef operator [](String path) => AnyFieldRef(path.split('.'));
}

/// One field of a document, with values of type [V].
@immutable
final class FieldRef<V> {
  /// Creates a reference. Every segment but the last is the name of a map.
  ///
  /// Values are given to the SDK as they are. For a class that it does not
  /// know, such as an enum, [encode] converts them. It is not called for
  /// `null`. Generated code passes the [rules] that [set] checks.
  const FieldRef(
    List<String> segments, {
    Object? Function(V value)? encode,
    FieldRules? rules,
  }) : _segments = segments,
       _encode = encode,
       _rules = rules;

  const FieldRef._id() : _segments = null, _encode = null, _rules = null;

  /// `null` for the id of the document.
  final List<String>? _segments;

  final Object? Function(V value)? _encode;

  /// Filters ignore it: a document may be older than a rule.
  final FieldRules? _rules;

  Object? _stored(Object? value) {
    final encode = _encode;
    return value == null || encode == null ? value : encode(value as V);
  }

  /// The field equals [value]. A `null` finds fields that are `null`, and not
  /// those that are missing.
  FireFilter isEqualTo(V value) => value == null
      ? _condition(_Operator.isNull, true)
      : _condition(_Operator.isEqualTo, _stored(value));

  /// The field exists, is not `null` and differs from [value].
  FireFilter isNotEqualTo(V value) => value == null
      ? _condition(_Operator.isNotNull, true)
      : _condition(_Operator.isNotEqualTo, _stored(value));

  /// The field is less than [value], which cannot be `null`.
  FireFilter isLessThan(V value) =>
      _condition(_Operator.isLessThan, _stored(value));

  /// The field is less than or equal to [value], which cannot be `null`.
  FireFilter isLessThanOrEqualTo(V value) =>
      _condition(_Operator.isLessThanOrEqualTo, _stored(value));

  /// The field is greater than [value], which cannot be `null`.
  FireFilter isGreaterThan(V value) =>
      _condition(_Operator.isGreaterThan, _stored(value));

  /// The field is greater than or equal to [value], which cannot be `null`.
  FireFilter isGreaterThanOrEqualTo(V value) =>
      _condition(_Operator.isGreaterThanOrEqualTo, _stored(value));

  /// The field equals one of 1 to 30 [values].
  FireFilter isIn(Iterable<V> values) =>
      _condition(_Operator.isIn, values.map(_stored).toList());

  /// The field exists, is not `null` and equals none of 1 to 10 [values].
  FireFilter isNotIn(Iterable<V> values) =>
      _condition(_Operator.isNotIn, values.map(_stored).toList());

  /// Smallest value first. Documents without the field are left out.
  ///
  /// The result can begin at a value, or right after it, and end at a value,
  /// or right before it:
  ///
  /// ```dart
  /// // Every name that begins with "Iz".
  /// clubs.orderBy(
  ///   (c) => c.name.ascending(startAt: 'Iz', endAt: 'Iz\uf8ff'),
  /// )
  /// ```
  ///
  /// With several orders, the values of all of them make up one position in the
  /// list. So an order can only have a bound when every order before it has the
  /// same one. Otherwise the query fails with
  /// [FirestoreErrorCode.invalidArgument]. A `null` is no bound.
  FireOrder ascending({V? startAt, V? startAfter, V? endAt, V? endBefore}) =>
      _order(
        isDescending: false,
        startAt: startAt,
        startAfter: startAfter,
        endAt: endAt,
        endBefore: endBefore,
      );

  /// Largest value first. Documents without the field are left out.
  ///
  /// The bounds are those of [ascending], in this direction: the result starts
  /// at the larger value.
  FireOrder descending({V? startAt, V? startAfter, V? endAt, V? endBefore}) =>
      _order(
        isDescending: true,
        startAt: startAt,
        startAfter: startAfter,
        endAt: endAt,
        endBefore: endBefore,
      );

  FireOrder _order({
    required bool isDescending,
    required V? startAt,
    required V? startAfter,
    required V? endAt,
    required V? endBefore,
  }) => FireOrder._(
    this,
    isDescending: isDescending,
    bounds: {
      _Bound.startAt: ?_stored(startAt),
      _Bound.startAfter: ?_stored(startAfter),
      _Bound.endAt: ?_stored(endAt),
      _Bound.endBefore: ?_stored(endBefore),
    },
  );

  /// Replaces the value.
  ///
  /// When [value] breaks a rule of the model, such as `@MaxLength(20)`, the
  /// update fails with [FirestoreErrorCode.invalidArgument] and sends nothing.
  FieldChange set(V value) {
    final stored = _stored(value);
    return FieldChange._(this, stored, _rules?.problemOf(stored, '$this'));
  }

  /// Removes the field from the document.
  ///
  /// The document must still fit the model afterwards.
  FieldChange delete() => FieldChange._(this, FieldValue.delete());

  FireFilter _condition(_Operator operator, Object? value) =>
      _Condition(this, operator, value);

  /// What the SDK needs to find the field.
  Object get _path {
    final segments = _segments;
    if (segments == null) return FieldPath.documentId;
    if (segments.isEmpty || segments.any((segment) => segment.isEmpty)) {
      throw _invalid('"${segments.join('.')}" is not the path of a field.');
    }
    // Both mean the same to the SDK, but fake_cloud_firestore needs strings.
    return segments.every(_simpleName.hasMatch)
        ? segments.join('.')
        : FieldPath(segments);
  }

  static final _simpleName = RegExp(r'^[A-Za-z_]\w*$');

  /// The path for an aggregate. The SDK takes a text only and splits it at the
  /// dots.
  String get _dottedPath {
    final segments = _segments ?? const [];
    if (segments.isEmpty || !segments.every(_textName.hasMatch)) {
      throw _invalid(
        'An aggregate cannot use "$this". A name there cannot be empty or '
        'contain one of . ~ * / [ ]',
      );
    }
    return segments.join('.');
  }

  static final _textName = RegExp(r'^[^.~*/\[\]]+$');

  bool _isSameAs(FieldRef<Object?> other) =>
      _contains(other) && other._contains(this);

  /// Whether this is the same field as [other], or a map that contains it.
  bool _contains(FieldRef<Object?> other) {
    final (mine, others) = (_segments, other._segments);
    if (mine == null || others == null) return mine == others;
    return mine.length <= others.length &&
        mine.indexed.every((entry) => others[entry.$1] == entry.$2);
  }

  /// The order in which Firestore sorts by several fields of its own choice.
  static int _byName(FieldRef<Object?> a, FieldRef<Object?> b) {
    final (left, right) = (a._segments!, b._segments!);
    for (var i = 0; i < left.length && i < right.length; i++) {
      final order = left[i].compareTo(right[i]);
      if (order != 0) return order;
    }
    return left.length.compareTo(right.length);
  }

  @override
  String toString() => _segments?.join('.') ?? 'documentId';
}

/// A field of a model without generated code. It takes any value.
final class AnyFieldRef extends FieldRef<Object?> {
  /// Creates a reference.
  const AnyFieldRef(super.segments);

  /// The same field as a number, for [FireQuery.sum] and [FireQuery.average].
  FieldRef<num?> get asNumber => FieldRef(_segments!);

  /// The field is a list that contains [value], which cannot be `null`.
  FireFilter contains(Object? value) =>
      _condition(_Operator.contains, _stored(value));

  /// The field is a list that contains at least one of 1 to 30 [values].
  FireFilter containsAny(Iterable<Object?> values) =>
      _condition(_Operator.containsAny, values.map(_stored).toList());

  /// Adds [by] to the number. A missing field counts as 0.
  ///
  /// The server adds, so no change of somebody else is lost.
  FieldChange increment(num by) =>
      FieldChange._(this, FieldValue.increment(by));

  /// Adds the [values] that the list does not contain yet.
  FieldChange arrayUnion(Iterable<Object?> values) =>
      FieldChange._(this, FieldValue.arrayUnion(values.map(_stored).toList()));

  /// Removes the [values] from the list, every time they occur.
  FieldChange arrayRemove(Iterable<Object?> values) =>
      FieldChange._(this, FieldValue.arrayRemove(values.map(_stored).toList()));

  /// Sets the time at which the server applies the change.
  FieldChange serverTimestamp() =>
      FieldChange._(this, FieldValue.serverTimestamp());
}

enum _Operator {
  isEqualTo,
  isNotEqualTo(isSorting: true),
  isLessThan(isSorting: true),
  isLessThanOrEqualTo(isSorting: true),
  isGreaterThan(isSorting: true),
  isGreaterThanOrEqualTo(isSorting: true),
  contains,
  containsAny(maxValues: 30),
  isIn(maxValues: 30),
  isNotIn(maxValues: 10, isSorting: true),
  isNull,
  isNotNull(isSorting: true);

  const _Operator({this.maxValues, this.isSorting = false});

  /// For an operator that takes several values.
  final int? maxValues;

  /// Whether Firestore sorts by the field, even when nobody asked for it.
  final bool isSorting;
}

/// A condition on documents. Create it from a [FieldRef].
///
/// Equal to another one with the same conditions in the same order.
///
/// ```dart
/// clubs.where(
///   (c) =>
///       c.city.isEqualTo('Izmir') &
///       (c.memberCount.isGreaterThan(100) | c.isOfficial.isEqualTo(true)),
/// )
/// ```
///
/// `&` binds tighter than `|`, as `&&` and `||` do. Put the conditions on both
/// sides in brackets when that is not what you mean.
@immutable
sealed class FireFilter {
  const FireFilter._();

  /// Both conditions are fulfilled.
  FireFilter operator &(FireFilter other) =>
      _Composite(isOr: false, [this, other]);

  /// At least one of the conditions is fulfilled.
  ///
  /// A condition that compares, such as `isGreaterThan` or `isNotEqualTo`, also
  /// sorts by its field. So the query never finds a document without that
  /// field, even if it fulfills the other condition.
  ///
  /// Firestore takes 30 alternatives in a query. It counts them after it has
  /// multiplied out every `&`, and each value of `isIn` and `containsAny` is an
  /// alternative too: `a.isIn([1, 2]) & (b | c)` has four. With more, the query
  /// fails with [FirestoreErrorCode.invalidArgument].
  FireFilter operator |(FireFilter other) =>
      _Composite(isOr: true, [this, other]);

  /// Every single condition.
  Iterable<_Condition> get _conditions;

  /// Throws a [FirestoreError] when a condition cannot be right.
  Filter _toNative();
}

final class _Composite extends FireFilter {
  /// Conditions that are joined in the same way become one list, because the
  /// SDK and the server would have to do it otherwise.
  _Composite(List<FireFilter> filters, {required this.isOr})
    : _filters = [
        for (final filter in filters)
          if (filter is _Composite && filter.isOr == isOr)
            ...filter._filters
          else
            filter,
      ],
      super._();

  final bool isOr;
  final List<FireFilter> _filters;

  @override
  Iterable<_Condition> get _conditions =>
      _filters.expand((filter) => filter._conditions);

  @override
  Filter _toNative() {
    final filters = [for (final filter in _filters) filter._toNative()];
    if (filters.length > _maxFilters) {
      throw _invalid(
        'The filter joins ${filters.length} conditions. '
        'It takes up to $_maxFilters.',
      );
    }
    // Both take a parameter for each condition.
    return Function.apply(isOr ? Filter.or : Filter.and, filters) as Filter;
  }

  static const _maxFilters = 30;

  @override
  bool operator ==(Object other) =>
      other is _Composite &&
      other.isOr == isOr &&
      listEquals(other._filters, _filters);

  @override
  int get hashCode => Object.hash(isOr, Object.hashAll(_filters));

  @override
  String toString() => '(${_filters.join(isOr ? ' | ' : ' & ')})';
}

final class _Condition extends FireFilter {
  const _Condition(this._field, this._operator, this._value) : super._();

  final FieldRef<Object?> _field;
  final _Operator _operator;
  final Object? _value;

  @override
  Iterable<_Condition> get _conditions => [this];

  /// The value for the SDK. Throws a [FirestoreError] when it cannot be right.
  Object get _checkedValue {
    final value = _value;
    if (value == null) {
      // The SDK would leave the condition out and return every document.
      throw _invalid('The filter ${_operator.name} on "$_field" has no value.');
    }
    if (_operator.maxValues case final max?) {
      final count = (value as List<Object?>).length;
      if (count == 0 || count > max) {
        throw _invalid(
          'The filter ${_operator.name} on "$_field" has $count values. '
          'It takes 1 to $max.',
        );
      }
    }
    return value;
  }

  /// The same as a [Filter] would do, but the SDK checks some combinations of
  /// conditions only here.
  Query<Json> _applyTo(Query<Json> query) {
    final field = _field._path;
    final value = _checkedValue;
    return switch (_operator) {
      _Operator.isEqualTo => query.where(field, isEqualTo: value),
      _Operator.isNotEqualTo => query.where(field, isNotEqualTo: value),
      _Operator.isLessThan => query.where(field, isLessThan: value),
      _Operator.isLessThanOrEqualTo => query.where(
        field,
        isLessThanOrEqualTo: value,
      ),
      _Operator.isGreaterThan => query.where(field, isGreaterThan: value),
      _Operator.isGreaterThanOrEqualTo => query.where(
        field,
        isGreaterThanOrEqualTo: value,
      ),
      _Operator.contains => query.where(field, arrayContains: value),
      _Operator.containsAny => query.where(
        field,
        arrayContainsAny: value as List<Object?>,
      ),
      _Operator.isIn => query.where(field, whereIn: value as List<Object?>),
      _Operator.isNotIn => query.where(
        field,
        whereNotIn: value as List<Object?>,
      ),
      _Operator.isNull => query.where(field, isNull: true),
      _Operator.isNotNull => query.where(field, isNull: false),
    };
  }

  @override
  Filter _toNative() {
    final field = _field._path;
    final value = _checkedValue;
    return switch (_operator) {
      _Operator.isEqualTo => Filter(field, isEqualTo: value),
      _Operator.isNotEqualTo => Filter(field, isNotEqualTo: value),
      _Operator.isLessThan => Filter(field, isLessThan: value),
      _Operator.isLessThanOrEqualTo => Filter(
        field,
        isLessThanOrEqualTo: value,
      ),
      _Operator.isGreaterThan => Filter(field, isGreaterThan: value),
      _Operator.isGreaterThanOrEqualTo => Filter(
        field,
        isGreaterThanOrEqualTo: value,
      ),
      _Operator.contains => Filter(field, arrayContains: value),
      _Operator.containsAny => Filter(
        field,
        arrayContainsAny: value as List<Object?>,
      ),
      _Operator.isIn => Filter(field, whereIn: value as List<Object?>),
      _Operator.isNotIn => Filter(field, whereNotIn: value as List<Object?>),
      _Operator.isNull => Filter(field, isNull: true),
      _Operator.isNotNull => Filter(field, isNull: false),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is _Condition &&
      other._field._isSameAs(_field) &&
      other._operator == _operator &&
      sameValue(other._value, _value);

  @override
  int get hashCode => Object.hash('$_field', _operator);

  @override
  String toString() => '$_field ${_operator.name} $_value';
}

/// Where the sorted documents begin or end.
enum _Bound {
  startAt,
  startAfter,
  endAt,
  endBefore;

  /// Narrows [query], which is sorted by [orders], to their bounds.
  static Query<Json> applyAll(List<FireOrder> orders, Query<Json> query) {
    bool has(_Bound bound) => orders.any((o) => o._bounds.containsKey(bound));
    if (has(startAt) && has(startAfter) || has(endAt) && has(endBefore)) {
      // The SDK would drop one of them.
      throw _invalid(
        'The orders mix a bound "at" with one "after" or "before".',
      );
    }
    return values.where(has).fold(query, (query, bound) {
      final position = [for (final order in orders) order._bounds[bound]];
      final missing = position.indexOf(null);
      if (missing != -1 && position.skip(missing).any((v) => v != null)) {
        throw _invalid(
          'The order by "${orders[missing]._field}" has no ${bound.name}, '
          'but a later one has.',
        );
      }
      final cursor = position.nonNulls;
      return switch (bound) {
        startAt => query.startAt(cursor),
        startAfter => query.startAfter(cursor),
        endAt => query.endAt(cursor),
        endBefore => query.endBefore(cursor),
      };
    });
  }
}

/// A sort order. Create it from a [FieldRef].
@immutable
final class FireOrder {
  const FireOrder._(
    this._field, {
    required bool isDescending,
    Map<_Bound, Object> bounds = const {},
  }) : _isDescending = isDescending,
       _bounds = bounds;

  final FieldRef<Object?> _field;
  final bool _isDescending;
  final Map<_Bound, Object> _bounds;

  Query<Json> _applyTo(Query<Json> query) =>
      query.orderBy(_field._path, descending: _isDescending);

  @override
  bool operator ==(Object other) =>
      other is FireOrder &&
      other._field._isSameAs(_field) &&
      other._isDescending == _isDescending &&
      sameValue(other._bounds, _bounds);

  @override
  int get hashCode => Object.hash('$_field', _isDescending);

  @override
  String toString() => '$_field ${_isDescending ? 'descending' : 'ascending'}';
}

/// A change of one field. Create it from a [FieldRef].
@immutable
final class FieldChange {
  const FieldChange._(this._field, this._value, [this._problem]);

  final FieldRef<Object?> _field;
  final Object? _value;

  /// Why the change cannot be sent, or `null`.
  final String? _problem;

  /// Collects [changes] for an update of the SDK.
  ///
  /// Throws a [FirestoreError] when a value breaks a rule. Also when two
  /// changes are about the same field, or about a map and something in it,
  /// because only one of them could win.
  static Map<Object, Object?> _toUpdate(Iterable<FieldChange> changes) {
    final fields = <FieldRef<Object?>>[];
    final update = <Object, Object?>{};
    for (final FieldChange(:_field, :_value, :_problem) in changes) {
      if (_problem != null) throw _invalid(_problem);
      if (_field._segments == null) {
        throw _invalid('The id of a document cannot be changed.');
      }
      for (final other in fields) {
        if (other._contains(_field) || _field._contains(other)) {
          throw _invalid('There are two changes of "$_field".');
        }
      }
      fields.add(_field);
      update[_field._path] = _value;
    }
    return update;
  }

  @override
  String toString() => '$_field: $_value';
}

FirestoreError _invalid(String message) =>
    FirestoreError(FirestoreErrorCode.invalidArgument, message: message);
