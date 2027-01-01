// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'movie.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
Movie _$MovieFromDoc(FireDoc $doc) {
  final $fields = FireMapReader('Movie', $doc.data);
  return Movie(
    id: $doc.id,
    title: $fields['title'].asString(),
    lead: $fields['lead'].orNull(
      ($value) => $value.asModel(RoleFireModel.fromFireMap),
    ),
    partOf: $fields['partOf'].orNull(
      ($value) => $value.asModel(c.MovieCollectionFireModel.fromFireMap),
    ),
  );
}

Map<String, Object?> _$MovieToMap(Movie $model) => {
  'title': $model.title,
  'lead': switch ($model.lead) {
    final $value? => RoleFireModel($value).toFireMap(),
    null => null,
  },
  'partOf': switch ($model.partOf) {
    final $value? => c.MovieCollectionFireModel($value).toFireMap(),
    null => null,
  },
};

/// The fields of [Movie].
final class MovieFields extends TypedFields {
  /// Creates the fields.
  const MovieFields();

  /// [Movie.title]
  FieldRef<String> get title => const FieldRef(['title']);

  /// [Movie.lead]
  RoleFieldRef<Role?> get lead => const RoleFieldRef(['lead']);

  /// [Movie.partOf]
  c.MovieCollectionFieldRef<c.MovieCollection?> get partOf =>
      const c.MovieCollectionFieldRef(['partOf']);
}

/// The collection of [Movie].
final class MovieCollection extends TypedCollection<Movie, MovieFields> {
  /// Creates the collection. A [cache] keeps single documents in memory.
  MovieCollection(super.fire, {super.cache})
    : super(
        path: 'movies',
        fields: const MovieFields(),
        fromDoc: _$MovieFromDoc,
        toMap: _$MovieToMap,
      );
}

/// The accessor of [MovieCollection].
extension MovieWonzyFire on WonzyFire {
  /// The collection of [Movie], without a cache in memory.
  MovieCollection get movies => MovieCollection(this);
}

@wonzyCodegenV1
Role _$RoleFromMap(Map<String, Object?> $map, [FireValueReader? $place]) {
  final $fields = FireMapReader('Role', $map, $place);
  return Role(
    $fields['name'].asString(),
    salary: $fields['salary'].orNull(($value) => $value.asInt()),
  );
}

Map<String, Object?> _$RoleToMap(Role $model) => {
  'name': $model.name,
  'salary': $model.salary,
};

/// Stores the model inside of a document.
extension RoleFireModel on Role {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Role fromFireMap(Map<String, Object?> map, [FireValueReader? place]) =>
      _$RoleFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$RoleToMap(this);
}

/// The fields of [Role] inside of a document.
final class RoleFieldRef<V extends Role?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const RoleFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(Role? $value) =>
      $value == null ? null : _$RoleToMap($value);

  /// [Role.name]
  FieldRef<String> get name => FieldRef(pathOf('name'));

  /// [Role.salary]
  FieldRef<int?> get salary => FieldRef(pathOf('salary'));
}
