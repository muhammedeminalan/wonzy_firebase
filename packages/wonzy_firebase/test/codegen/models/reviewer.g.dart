// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reviewer.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
Reviewer _$ReviewerFromMap(
  Map<String, Object?> $map, [
  FireValueReader? $place,
]) {
  final $fields = FireMapReader('Reviewer', $map, $place);
  return Reviewer(
    name: $fields['name'].asString(),
    age: $fields['age'].orNull(($value) => $value.asInt()),
    friend: $fields['friend'].orNull(
      ($value) => $value.asModel(ReviewerFireModel.fromFireMap),
    ),
  );
}

Map<String, Object?> _$ReviewerToMap(Reviewer $model) => {
  'name': $model.name,
  'age': $model.age,
  'friend': switch ($model.friend) {
    final $value? => ReviewerFireModel($value).toFireMap(),
    null => null,
  },
};

/// Stores the model inside of a document.
extension ReviewerFireModel on Reviewer {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Reviewer fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$ReviewerFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$ReviewerToMap(this);

  /// What a write may contain. The document that contains the model checks it.
  static Map<String, FieldRules> fireRules() => const {
    'name': FieldRules(maxLength: 5, isNotEmpty: true),
    'age': FieldRules(min: 18),
    'friend': FieldRules(fields: ReviewerFireModel.fireRules),
  };
}

/// The fields of [Reviewer] inside of a document.
final class ReviewerFieldRef<V extends Reviewer?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const ReviewerFieldRef(super.segments)
    : super(
        encode: _encode,
        rules: const FieldRules(fields: ReviewerFireModel.fireRules),
      );

  static Object? _encode(Reviewer? $value) =>
      $value == null ? null : _$ReviewerToMap($value);

  /// [Reviewer.name]
  FieldRef<String> get name => FieldRef(
    pathOf('name'),
    rules: const FieldRules(maxLength: 5, isNotEmpty: true),
  );

  /// [Reviewer.age]
  FieldRef<int?> get age =>
      FieldRef(pathOf('age'), rules: const FieldRules(min: 18));

  /// [Reviewer.friend]
  ReviewerFieldRef<Reviewer?> get friend => ReviewerFieldRef(pathOf('friend'));
}
