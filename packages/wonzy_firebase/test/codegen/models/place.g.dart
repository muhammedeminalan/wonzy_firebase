// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'place.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
Place _$PlaceFromMap(Map<String, Object?> $map, [FireValueReader? $place]) {
  final $fields = FireMapReader('Place', $map, $place);
  return Place(
    city: $fields['city'].asString(),
    zone: $fields['zone'].orDefault(
      Zone.north,
      ($value) => $value.asEnum(Zone.values),
    ),
  );
}

Map<String, Object?> _$PlaceToMap(Place $model) => {
  'city': $model.city,
  'zone': EnumName($model.zone).name,
};

/// Stores the model inside of a document.
extension PlaceFireModel on Place {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Place fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$PlaceFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$PlaceToMap(this);
}

/// The fields of [Place] inside of a document.
final class PlaceFieldRef<V extends Place?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const PlaceFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(Place? $value) =>
      $value == null ? null : _$PlaceToMap($value);

  /// [Place.city]
  FieldRef<String> get city => FieldRef(pathOf('city'));

  /// [Place.zone]
  FieldRef<Zone> get zone =>
      FieldRef(pathOf('zone'), encode: ($value) => EnumName($value).name);
}
