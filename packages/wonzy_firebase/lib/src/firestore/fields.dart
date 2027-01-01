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
base class FieldRef<V> {
  /// Creates a reference. Every segment but the last is the name of a map.
  ///
  /// Values are stored as they are, except for times and enums, which become
  /// timestamps and names. [encode] converts any other class. It is not called
  /// for `null`.
  const FieldRef(List<String> segments, {Object? Function(V value)? encode})
    : _segments = segments,
      _encode = encode;

  const FieldRef._id() : _segments = null, _encode = null;

  /// `null` for the id of the document.
  final List<String>? _segments;

  final Object? Function(V value)? _encode;

  Object? _stored(Object? value) {
    final encode = _encode;
    if (value == null || encode == null) return encodeValue(value);
    return encodeValue(encode(value as V));
  }

  /// The field equals [value]. A `null` finds fields that are `null`, and not
  /// those that are missing.
  FireFilter isEqualTo(V value) => value == null
      ? _condition(_Operator.isNull, true)
      : _condition(_Operator.isEqualTo, _stored(value));

  /// The field exists, is not `null` and differs from [value].
  FireFilter isNotEqualTo(V value) => value == null
      ? _condition(_Operator.isNull, false)
      : _condition(_Operator.isNotEqualTo, _stored(value));

  /// The field is less than [value].
  FireFilter isLessThan(V value) =>
      _condition(_Operator.isLessThan, _stored(value));

  /// The field is less than or equal to [value].
  FireFilter isLessThanOrEqualTo(V value) =>
      _condition(_Operator.isLessThanOrEqualTo, _stored(value));

  /// The field is greater than [value].
  FireFilter isGreaterThan(V value) =>
      _condition(_Operator.isGreaterThan, _stored(value));

  /// The field is greater than or equal to [value].
  FireFilter isGreaterThanOrEqualTo(V value) =>
      _condition(_Operator.isGreaterThanOrEqualTo, _stored(value));

  /// The field equals one of 1 to 30 [values].
  FireFilter isIn(Iterable<V> values) =>
      _condition(_Operator.isIn, values.map(_stored).toList());

  /// The field exists, is not `null` and equals none of 1 to 10 [values].
  FireFilter isNotIn(Iterable<V> values) =>
      _condition(_Operator.isNotIn, values.map(_stored).toList());

  /// Smallest value first. Documents without the field are left out.
  FireOrder ascending() => FireOrder._(this, isDescending: false);

  /// Largest value first. Documents without the field are left out.
  FireOrder descending() => FireOrder._(this, isDescending: true);

  /// Replaces the value.
  FieldChange set(V value) => FieldChange._(this, _stored(value));

  /// Removes the field from the document.
  ///
  /// The document must still fit the model afterwards.
  FieldChange delete() => FieldChange._(this, FieldValue.delete());

  FireFilter _condition(_Operator operator, Object? value) =>
      FireFilter._(this, operator, value);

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

  @override
  String toString() => _segments?.join('.') ?? 'documentId';
}

/// A field of a model without generated code. It takes any value.
final class AnyFieldRef extends FieldRef<Object?> {
  /// Creates a reference.
  const AnyFieldRef(super.segments);

  /// The field is a list that contains [value].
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
  isNotEqualTo,
  isLessThan,
  isLessThanOrEqualTo,
  isGreaterThan,
  isGreaterThanOrEqualTo,
  contains,
  containsAny(maxValues: 30),
  isIn(maxValues: 30),
  isNotIn(maxValues: 10),
  isNull;

  const _Operator({this.maxValues});

  /// For an operator that takes several values.
  final int? maxValues;
}

/// A condition on documents. Create it from a [FieldRef].
@immutable
final class FireFilter {
  const FireFilter._(this._field, this._operator, this._value);

  final FieldRef<Object?> _field;
  final _Operator _operator;
  final Object? _value;

  /// Throws a [FirestoreError] when the condition cannot be right.
  Query<Json> _applyTo(Query<Json> query) {
    final field = _field._path;
    final value = _value;
    if (_operator.maxValues case final max?) {
      final count = (value! as List<Object?>).length;
      if (count == 0 || count > max) {
        throw _invalid(
          'The filter ${_operator.name} on "$_field" has $count values. '
          'It takes 1 to $max.',
        );
      }
    }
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
        arrayContainsAny: value! as List<Object?>,
      ),
      _Operator.isIn => query.where(field, whereIn: value! as List<Object?>),
      _Operator.isNotIn => query.where(
        field,
        whereNotIn: value! as List<Object?>,
      ),
      _Operator.isNull => query.where(field, isNull: value! as bool),
    };
  }

  @override
  String toString() => '$_field ${_operator.name} $_value';
}

/// A sort order. Create it from a [FieldRef].
@immutable
final class FireOrder {
  const FireOrder._(this._field, {required bool isDescending})
    : _isDescending = isDescending;

  final FieldRef<Object?> _field;
  final bool _isDescending;

  Query<Json> _applyTo(Query<Json> query) =>
      query.orderBy(_field._path, descending: _isDescending);

  @override
  String toString() => '$_field ${_isDescending ? 'descending' : 'ascending'}';
}

/// A change of one field. Create it from a [FieldRef].
@immutable
final class FieldChange {
  const FieldChange._(this._field, this._value);

  final FieldRef<Object?> _field;
  final Object? _value;

  /// Collects [changes] for an update of the SDK.
  ///
  /// Throws a [FirestoreError] when a field occurs twice, because only one of
  /// the changes could win.
  static Map<Object, Object?> _toUpdate(Iterable<FieldChange> changes) {
    final update = <Object, Object?>{};
    for (final FieldChange(:_field, :_value) in changes) {
      if (_field._segments == null) {
        throw _invalid('The id of a document cannot be changed.');
      }
      final path = _field._path;
      if (update.containsKey(path)) {
        throw _invalid('There are two changes of "$_field".');
      }
      update[path] = _value;
    }
    return update;
  }

  @override
  String toString() => '$_field: $_value';
}

FirestoreError _invalid(String message) =>
    FirestoreError(FirestoreErrorCode.invalidArgument, message: message);
