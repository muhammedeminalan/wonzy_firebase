import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';

/// What a stored value must be like to be written.
///
/// Only generated code uses it. It changes in a major version only, because an
/// app can have different minor versions of this package and the generator.
/// The annotations `@Min`, `@Max`, `@MaxLength` and `@NotEmpty` describe the
/// rules.
@immutable
final class FieldRules {
  /// Describes the rules of one value. `null` breaks none of them.
  const FieldRules({
    this.min,
    this.max,
    this.maxLength,
    this.isNotEmpty = false,
    this.items,
    this.fields,
  });

  /// The smallest number that is allowed.
  final num? min;

  /// The largest number that is allowed.
  final num? max;

  /// The largest length of a `String`, a list or a map.
  final int? maxLength;

  /// Whether a `String`, a list or a map needs at least one element.
  final bool isNotEmpty;

  /// The rules of every item of a list, or of every value of a map.
  final FieldRules? items;

  /// The rules of the fields of a map, under their stored names.
  ///
  /// A function, because a model can contain itself.
  final Map<String, FieldRules> Function()? fields;

  /// Returns the document [data] when every field follows its rule in [rules].
  ///
  /// Throws a [FirestoreError] with the name of the first field that does not,
  /// as a field of [model]. The message never contains the value.
  static Map<String, Object?> checked(
    String model,
    Map<String, FieldRules> rules,
    Map<String, Object?> data,
  ) {
    final problem = _problemOfFields(rules, data, model);
    if (problem == null) return data;
    throw FirestoreError(FirestoreErrorCode.invalidArgument, message: problem);
  }

  /// What is wrong with [value], which messages call [place], or `null`.
  String? problemOf(Object? value, String place) {
    final problem = switch (value) {
      // Written like this, NaN is outside of every limit.
      final num value when min != null && !(value >= min!) =>
        'must be at least $min',
      final num value when max != null && !(value <= max!) =>
        'must be at most $max',
      _ => _problemOfLength(switch (value) {
        final String value => value.length,
        final Iterable<Object?> value => value.length,
        final Map<Object?, Object?> value => value.length,
        _ => null,
      }),
    };
    if (problem != null) return 'The field "$place" $problem.';
    if (value is Map<String, Object?>) {
      if (fields case final fields?) {
        return _problemOfFields(fields(), value, place);
      }
      // A key may be private.
      return _firstProblem(value.values.map((item) => (item, '$place[*]')));
    }
    return value is Iterable<Object?> ? problemOfItems(value, place) : null;
  }

  /// Like [problemOf], for [values] that are added to the list at [place].
  String? problemOfItems(Iterable<Object?> values, String place) =>
      _firstProblem(
        values.indexed.map((item) => (item.$2, '$place[${item.$1}]')),
      );

  String? _firstProblem(Iterable<(Object?, String)> values) {
    final items = this.items;
    if (items == null) return null;
    for (final (value, place) in values) {
      if (items.problemOf(value, place) case final problem?) return problem;
    }
    return null;
  }

  String? _problemOfLength(int? length) {
    if (length == null) return null;
    if (isNotEmpty && length == 0) return 'must not be empty';
    final max = maxLength;
    if (max == null || length <= max) return null;
    return 'must have a length of at most $max';
  }

  static String? _problemOfFields(
    Map<String, FieldRules> rules,
    Map<String, Object?> data,
    String place,
  ) {
    for (final MapEntry(key: field, value: rule) in rules.entries) {
      if (rule.problemOf(data[field], '$place.$field') case final problem?) {
        return problem;
      }
    }
    return null;
  }
}
