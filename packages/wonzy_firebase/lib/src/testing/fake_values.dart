import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart'
    show FieldValuePlatform;
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';

/// A server time that is not set yet.
final class PendingTime {
  /// The device guesses [estimate].
  const PendingTime(this.estimate);

  /// The time at which the device wrote.
  final Timestamp estimate;
}

/// Turns [value] into what Firestore stores, as a copy.
///
/// The time takes the place of a server timestamp. Throws an [ArgumentError]
/// for a value that Firestore cannot store, or cannot store in a list.
Object? encodeValue(
  Object? value, {
  required Object time,
  bool isInList = false,
}) => switch (value) {
  null ||
  bool() ||
  num() ||
  String() ||
  Timestamp() ||
  GeoPoint() ||
  Blob() ||
  VectorValue() ||
  DocumentReference() => value,
  DateTime() => Timestamp.fromDate(value),
  FieldValue() when isInList => throw ArgumentError.value(
    value,
    'value',
    'a list cannot contain this',
  ),
  FieldValue() => switch (applyFieldValue(value, null, time: time)) {
    deletedField => throw ArgumentError.value(
      value,
      'value',
      'only an update can delete a field',
    ),
    final value => value,
  },
  Map<Object?, Object?>() => encodeFields(
    value,
    time: time,
    isInList: isInList,
  ),
  Iterable<Object?>() => _encodeItems(value, time: time),
  _ => throw ArgumentError.value(value, 'value', 'Firestore cannot store this'),
};

List<Object?> _encodeItems(Iterable<Object?> items, {required Object time}) => [
  for (final item in items)
    if (item is Iterable)
      throw ArgumentError.value(items, 'value', 'a list cannot contain lists')
    else
      encodeValue(item, time: time, isInList: true),
];

/// Turns every value of [fields] into what Firestore stores, as a copy.
Json encodeFields(
  Map<Object?, Object?> fields, {
  required Object time,
  bool isInList = false,
}) => {
  for (final MapEntry(:key, :value) in fields.entries)
    checkKey(key): encodeValue(value, time: time, isInList: isInList),
};

/// The name of a field. Throws an [ArgumentError] when it is not a text.
String checkKey(Object? key) => key is String
    ? key
    : throw ArgumentError.value(key, 'key', 'a map needs texts as keys');

/// A copy of [value] whose lists and maps nobody else can change.
Object? copyOf(Object? value) => switch (value) {
  Map<Object?, Object?>() => {
    for (final MapEntry(:key, :value) in value.entries) key: copyOf(value),
  },
  Iterable<Object?>() => [for (final item in value) copyOf(item)],
  _ => value,
};

/// What a field becomes that an update deletes.
const Object deletedField = #deleted;

/// The new value of a field that is [before], or [deletedField].
Object? applyFieldValue(
  FieldValue value,
  Object? before, {
  required Object time,
}) {
  // Only the platform interface knows what a FieldValue does. The class that
  // it returns is not exported.
  // ignore_for_file: avoid_dynamic_calls
  final dynamic delegate = FieldValuePlatform.getDelegate(value);
  final String type;
  final Object? operand;
  try {
    type = (delegate.type as Enum).name;
    operand = delegate.value;
  } on Object {
    throw StateError(
      'This FieldValue comes from a ${delegate.runtimeType}, not from '
      'cloud_firestore. The package fake_cloud_firestore replaces every '
      'FieldValue as soon as a FakeFirebaseFirestore exists, so a test file '
      'can use it or FakeFirestore, but not both.',
    );
  }
  // Not only when they are needed: a wrong one has to fail right away, and not
  // when the queue is sent.
  final items = operand is Iterable
      ? _encodeItems(operand, time: time)
      : const <Object?>[];
  final list = before is List<Object?> ? before : const <Object?>[];
  return switch (type) {
    'serverTimestamp' => time,
    'delete' => deletedField,
    'incrementInteger' ||
    'incrementDouble' => (before is num ? before : 0) + (operand! as num),
    'arrayUnion' => items.fold<List<Object?>>(
      [...list],
      (all, item) =>
          all.any((other) => isSame(other, item)) ? all : [...all, item],
    ),
    'arrayRemove' => [
      for (final item in list)
        if (!items.any((other) => isSame(other, item))) item,
    ],
    _ => throw UnimplementedError('FakeFirestore does not support $type.'),
  };
}

/// Turns stored [fields] into what a snapshot returns, as a copy.
Map<String, dynamic> snapshotFields(
  Json fields,
  ServerTimestampBehavior times,
) => {
  for (final MapEntry(:key, :value) in fields.entries)
    key: _snapshotValue(value, times),
};

Object? _snapshotValue(Object? value, ServerTimestampBehavior times) =>
    switch (value) {
      PendingTime(:final estimate) =>
        times == ServerTimestampBehavior.estimate ? estimate : null,
      Json() => snapshotFields(value, times),
      List<Object?>() => [
        for (final item in value) _snapshotValue(item, times),
      ],
      _ => value,
    };

/// The value at [path] in [fields], and whether there is one.
({bool exists, Object? value}) readPath(Json fields, List<String> path) {
  Object? value = fields;
  for (final segment in path) {
    if (value is! Json || !value.containsKey(segment)) {
      return (exists: false, value: null);
    }
    value = value[segment];
  }
  return (exists: true, value: value);
}

/// A copy of [fields] in which [change] has replaced the value at [path].
///
/// Creates the maps that lead to it, but not to delete something there.
Json writePath(
  Json fields,
  List<String> path,
  Object? Function(Object? before) change,
) {
  final name = path.first;
  final before = fields[name];
  final after = path.length == 1
      ? change(before)
      : writePath(before is Json ? before : const {}, path.sublist(1), change);
  if (after is Json && after.isEmpty && path.length > 1 && before is! Json) {
    return fields;
  }
  return {
    for (final MapEntry(:key, :value) in fields.entries)
      if (key != name) key: value,
    if (!identical(after, deletedField)) name: after,
  };
}

/// Whether Firestore treats two stored values as equal.
bool isSame(Object? a, Object? b) => compareValues(a, b) == 0;

/// Whether two stored values have the same type for Firestore. Only these can
/// be compared with `<` and the like.
bool isComparable(Object? a, Object? b) => _rank(a) == _rank(b);

/// The order of stored values of any type.
///
/// See https://firebase.google.com/docs/firestore/manage-data/data-types
int compareValues(Object? a, Object? b) {
  final types = _rank(a).compareTo(_rank(b));
  if (types != 0) return types;
  return switch ((a, b)) {
    (final bool a, final bool b) => (a ? 1 : 0).compareTo(b ? 1 : 0),
    (final num a, final num b) => switch ((a.isNaN, b.isNaN)) {
      (true, true) => 0,
      (true, false) => -1,
      (false, true) => 1,
      _ => a == b ? 0 : (a < b ? -1 : 1),
    },
    (final Timestamp a, final Timestamp b) => a.compareTo(b),
    (PendingTime(estimate: final a), PendingTime(estimate: final b)) =>
      a.compareTo(b),
    // A time that is not set yet comes after every other.
    (PendingTime(), _) => 1,
    (_, PendingTime()) => -1,
    (final String a, final String b) => compareTexts(a, b),
    (final Blob a, final Blob b) => _compareLists(a.bytes, b.bytes),
    (final DocumentReference a, final DocumentReference b) => _compareLists(
      a.path.split('/'),
      b.path.split('/'),
    ),
    (final GeoPoint a, final GeoPoint b) => _compareLists(
      [a.latitude, a.longitude],
      [b.latitude, b.longitude],
    ),
    // The one with fewer numbers comes first, whatever they are.
    (final VectorValue a, final VectorValue b) => _compareLists(
      [a.toArray().length, ...a.toArray()],
      [b.toArray().length, ...b.toArray()],
    ),
    (final List<Object?> a, final List<Object?> b) => _compareLists(a, b),
    (final Json a, final Json b) => _compareLists(_sorted(a), _sorted(b)),
    _ => 0,
  };
}

/// Compares as Firestore does, by the bytes of UTF-8. That is the order of the
/// code points, and not the one of [String.compareTo].
int compareTexts(String a, String b) =>
    _compareLists(a.runes.toList(), b.runes.toList());

List<Object?> _sorted(Json fields) => [
  for (final key in fields.keys.toList()..sort(compareTexts)) ...[
    key,
    fields[key],
  ],
];

int _compareLists(List<Object?> a, List<Object?> b) {
  for (var i = 0; i < a.length && i < b.length; i++) {
    final order = compareValues(a[i], b[i]);
    if (order != 0) return order;
  }
  return a.length.compareTo(b.length);
}

int _rank(Object? value) => switch (value) {
  null => 0,
  bool() => 1,
  num() => 2,
  Timestamp() || PendingTime() => 3,
  String() => 4,
  Blob() => 5,
  DocumentReference() => 6,
  GeoPoint() => 7,
  List<Object?>() => 8,
  VectorValue() => 9,
  _ => 10,
};
