import 'package:cloud_firestore/cloud_firestore.dart';

/// Reads the fields of a document, or of a map inside of one.
///
/// Only generated code uses it. It changes in a major version only, because an
/// app can have different minor versions of this package and the generator.
/// A value that does not fit is a [FormatException] with the place of the
/// value and the expected type, such as
/// `Club.tags[2]: expected a String, found an int.` It never contains the
/// value itself or a key of a map, which may be private: the place of a value
/// in a map is `Club.scores[*]`.
final class FireMapReader {
  /// Reads [_fields].
  ///
  /// Messages call them fields of [model], or of the field at [place] when the
  /// map is the value of one.
  const FireMapReader(String model, this._fields, [FireValueReader? place])
    : _owner = place ?? model;

  final Map<String, Object?> _fields;
  final Object _owner;

  /// The value of [field], which may be missing.
  FireValueReader operator [](String field) {
    final value = _fields[field];
    return FireValueReader._(
      value,
      _owner,
      field,
      isMissing: value == null && !_fields.containsKey(field),
    );
  }
}

/// Reads one value of a document as the type that a model declares.
///
/// Only generated code uses it, see [FireMapReader].
final class FireValueReader {
  const FireValueReader._(
    this._value,
    this._owner,
    this._key, {
    bool isMissing = false,
  }) : _isMissing = isMissing;

  final Object? _value;

  /// What the value is a part of: a [FireValueReader], or the name of a model.
  final Object _owner;

  /// The name of a field, the index in a list, or `null` in a map.
  final Object? _key;

  final bool _isMissing;

  /// The value as [read] returns it, or `null` when it is null or missing.
  T? orNull<T extends Object>(T Function(FireValueReader value) read) =>
      _value == null ? null : read(this);

  /// The value as [read] returns it, or [defaultValue] when it is missing.
  ///
  /// Documents that are older than a field can be read this way. A stored
  /// `null` is not missing.
  T orDefault<T>(T defaultValue, T Function(FireValueReader value) read) =>
      _isMissing ? defaultValue : read(this);

  /// The value as a `String`.
  String asString() => switch (_value) {
    final String value => value,
    _ => _fail('a String'),
  };

  /// The value as an `int`.
  ///
  /// Accepts a whole `double`: JavaScript has one type for all numbers.
  int asInt() => switch (_value) {
    final int value => value,
    final double value when value.isFinite && value == value.toInt() =>
      value.toInt(),
    _ => _fail('an int'),
  };

  /// The value as a `double`.
  ///
  /// Accepts an `int`: some platforms return a whole `double` as one.
  double asDouble() => switch (_value) {
    final num value => value.toDouble(),
    _ => _fail('a double'),
  };

  /// The value as an `int` or a `double`, however it is stored.
  num asNum() => switch (_value) {
    final num value => value,
    _ => _fail('a num'),
  };

  /// The value as a `bool`.
  bool asBool() => switch (_value) {
    final bool value => value,
    _ => _fail('a bool'),
  };

  /// The value as a [DateTime], which is what the runtime makes of every
  /// [Timestamp] before a model is read. A [Timestamp] itself does not fit.
  DateTime asDateTime() => switch (_value) {
    final DateTime value => value,
    _ => _fail('a DateTime'),
  };

  /// The value as a [GeoPoint].
  GeoPoint asGeoPoint() => switch (_value) {
    final GeoPoint value => value,
    _ => _fail('a GeoPoint'),
  };

  /// The value as a [Blob].
  Blob asBlob() => switch (_value) {
    final Blob value => value,
    _ => _fail('a Blob'),
  };

  /// The value as a [DocumentReference].
  DocumentReference<Map<String, dynamic>> asReference() => switch (_value) {
    final DocumentReference<Map<String, dynamic>> value => value,
    _ => _fail('a DocumentReference'),
  };

  /// What is stored for [value], and [asEnum] reads. `null` stays `null`.
  ///
  /// An enum, or an extension in the library of a model, can have a `name` of
  /// its own, which is not the one that is stored.
  static String? nameOf(Enum? value) => value?.name;

  /// The value of [values] whose name is stored.
  E asEnum<E extends Enum>(List<E> values) {
    final name = asString();
    for (final value in values) {
      if (value.name == name) return value;
    }
    final names = values.map((value) => value.name).join(', ');
    throw FormatException('$this: expected one of $names, found another text.');
  }

  /// The value as a list whose items [read] returns.
  List<T> asList<T>(T Function(FireValueReader value) read) =>
      _items(read).toList();

  /// The stored list as a set whose items [read] returns.
  Set<T> asSet<T>(T Function(FireValueReader value) read) =>
      _items(read).toSet();

  Iterable<T> _items<T>(T Function(FireValueReader value) read) {
    final items = _value;
    if (items is! List<Object?>) _fail('a List');
    return items.indexed.map(
      (item) => read(FireValueReader._(item.$2, this, item.$1)),
    );
  }

  /// The value as a map whose values [read] returns.
  Map<String, V> asMap<V>(V Function(FireValueReader value) read) => {
    for (final MapEntry(:key, :value) in _map().entries)
      key: read(FireValueReader._(value, this, null)),
  };

  /// The stored map as a model, which [read] creates.
  ///
  /// [read] passes `place` on to its [FireMapReader], so messages start with
  /// the document.
  T asModel<T>(
    T Function(Map<String, Object?> map, FireValueReader place) read,
  ) => read(_map(), this);

  Map<String, Object?> _map() => switch (_value) {
    final Map<String, Object?> value => value,
    _ => _fail('a Map'),
  };

  Never _fail(String expected) => throw FormatException(
    _isMissing
        ? '$this: expected $expected, but the field is missing.'
        : '$this: expected $expected, found ${_typeOf(_value)}.',
  );

  /// The place of the value, such as `Club.tags[2]`.
  @override
  String toString() => switch (_key) {
    null => '$_owner[*]',
    final int index => '$_owner[$index]',
    final name => '$_owner.$name',
  };
}

/// Names of types are not reliable on the web, where a release build shortens
/// them.
String _typeOf(Object? value) => switch (value) {
  null => 'null',
  String() => 'a String',
  int() => 'an int',
  double() => 'a double',
  bool() => 'a bool',
  DateTime() => 'a DateTime',
  Timestamp() => 'a Timestamp',
  List<Object?>() => 'a List',
  Map<Object?, Object?>() => 'a Map',
  GeoPoint() => 'a GeoPoint',
  Blob() => 'a Blob',
  DocumentReference<Object?>() => 'a DocumentReference',
  _ => 'an unsupported type',
};
