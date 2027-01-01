// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'movie_collection.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
MovieCollection _$MovieCollectionFromMap(
  Map<String, Object?> $map, [
  FireValueReader? $place,
]) {
  final $fields = FireMapReader('MovieCollection', $map, $place);
  return MovieCollection($fields['title'].asString());
}

Map<String, Object?> _$MovieCollectionToMap(MovieCollection $model) => {
  'title': $model.title,
};

/// Stores the model inside of a document.
extension MovieCollectionFireModel on MovieCollection {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static MovieCollection fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$MovieCollectionFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$MovieCollectionToMap(this);
}

/// The fields of [MovieCollection] inside of a document.
final class MovieCollectionFieldRef<V extends MovieCollection?>
    extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const MovieCollectionFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(MovieCollection? $value) =>
      $value == null ? null : _$MovieCollectionToMap($value);

  /// [MovieCollection.title]
  FieldRef<String> get title => FieldRef(pathOf('title'));
}
