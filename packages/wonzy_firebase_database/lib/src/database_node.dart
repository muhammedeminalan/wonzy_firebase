import 'package:meta/meta.dart';

/// A place in the database with its data, ready to be turned into a model.
@immutable
final class DatabaseNode {
  /// Creates a node, for example to test the function that parses it.
  const DatabaseNode({
    required this.key,
    required this.path,
    required this.value,
  });

  /// The last part of [path].
  final String key;

  /// The full path, such as `rooms/a/messages/b`.
  final String path;

  /// What is stored here: a `bool`, `num`, `String`, `List` or `Map`.
  ///
  /// A number without decimals, up to 2^53, is always an `int`, also when it
  /// was written as a `double`: `5.0` comes back as `5`. So read a number that
  /// can have decimals with `(value as num).toDouble()`, and never with
  /// `value as double`.
  ///
  /// A map whose keys are small whole numbers can come back as a list, with
  /// `null` for those that are missing.
  final Object value;

  /// The children of this place by key, when [value] is a map or a list.
  ///
  /// Throws a [FormatException] when it is neither. In a function that parses,
  /// this becomes an error with the path.
  Map<String, Object?> get fields => switch (value) {
    final Map<String, Object?> fields => fields,
    final List<Object?> items => {
      for (final (index, item) in items.indexed) '$index': ?item,
    },
    _ => throw const FormatException('There are no fields here.'),
  };

  @override
  String toString() => 'DatabaseNode($path)';
}

/// Above it a `double` does not have every whole number.
const _maxExact = 9007199254740992;

/// Converts what the SDK returned: the keys of every map become [String], and a
/// `double` without decimals an `int`, also inside lists and maps.
///
/// Only some SDKs return an `int` for a whole number that they have read. Those
/// of Apple platforms do not for what this device wrote as a `double`, and the
/// web never does when it is compiled to WebAssembly.
Object? decodeValue(Object? value) => switch (value) {
  Map<Object?, Object?>() => <String, Object?>{
    for (final MapEntry(:key, :value) in value.entries)
      '$key': decodeValue(value),
  },
  List<Object?>() => [for (final item in value) decodeValue(item)],
  double() when value.abs() <= _maxExact && value == value.truncateToDouble() =>
    value.toInt(),
  _ => value,
};
