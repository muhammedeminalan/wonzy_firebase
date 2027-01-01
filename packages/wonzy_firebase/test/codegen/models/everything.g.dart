// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'everything.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

// Something in the models is deprecated, and old documents still have it.
// ignore_for_file: deprecated_member_use_from_same_package

@wonzyCodegenV1
Everything _$EverythingFromMap(
  Map<String, Object?> $map, [
  FireValueReader? $place,
]) {
  final $fields = FireMapReader('Everything', $map, $place);
  return Everything(
    text: $fields['text'].asString(),
    count: $fields['count'].asInt(),
    ratio: $fields['ratio'].asDouble(),
    amount: $fields['amount'].asNum(),
    isOpen: $fields['isOpen'].asBool(),
    time: $fields['time'].asDateTime(),
    point: $fields['point'].asGeoPoint(),
    bytes: $fields['bytes'].asBlob(),
    reference: $fields['reference'].asReference(),
    color: $fields['color'].asEnum(Color.values),
    city: $fields['city'].asEnum(City.values),
    place: $fields['place'].asModel(p.PlaceFireModel.fromFireMap),
    texts: $fields['texts'].asList(($value) => $value.asString()),
    numbers: $fields['numbers'].asSet(($value) => $value.asInt()),
    scores: $fields['scores'].asMap(($value) => $value.asDouble()),
    colors: $fields['colors'].asList(($value) => $value.asEnum(Color.values)),
    cities: $fields['cities'].asSet(($value) => $value.asEnum(City.values)),
    palette: $fields['palette'].asMap(($value) => $value.asEnum(Color.values)),
    places: $fields['places'].asList(
      ($value) => $value.asModel(p.PlaceFireModel.fromFireMap),
    ),
    deep: $fields['deep'].asMap(
      ($value) => $value.asList(
        ($value) => $value.orNull(
          ($value) => $value.asMap(
            ($value) => $value.asSet(
              ($value) => $value.orNull(($value) => $value.asDateTime()),
            ),
          ),
        ),
      ),
    ),
  );
}

Map<String, Object?> _$EverythingToMap(Everything $model) => {
  'text': $model.text,
  'count': $model.count,
  'ratio': $model.ratio,
  'amount': $model.amount,
  'isOpen': $model.isOpen,
  'time': $model.time,
  'point': $model.point,
  'bytes': $model.bytes,
  'reference': $model.reference,
  'color': EnumName($model.color).name,
  'city': EnumName($model.city).name,
  'place': p.PlaceFireModel($model.place).toFireMap(),
  'texts': $model.texts,
  'numbers': $model.numbers.toList(),
  'scores': $model.scores,
  'colors': $model.colors.map(($value) => EnumName($value).name).toList(),
  'cities': $model.cities.map(($value) => EnumName($value).name).toList(),
  'palette': $model.palette.map(
    ($key, $value) => MapEntry($key, EnumName($value).name),
  ),
  'places': $model.places
      .map(($value) => p.PlaceFireModel($value).toFireMap())
      .toList(),
  'deep': $model.deep.map(
    ($key, $value) => MapEntry(
      $key,
      $value
          .map(
            ($value) =>
                $value?.map(($key, $value) => MapEntry($key, $value.toList())),
          )
          .toList(),
    ),
  ),
};

/// Stores the model inside of a document.
extension EverythingFireModel on Everything {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Everything fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$EverythingFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$EverythingToMap(this);
}

@wonzyCodegenV1
Nothing _$NothingFromMap(Map<String, Object?> $map, [FireValueReader? $place]) {
  final $fields = FireMapReader('Nothing', $map, $place);
  return Nothing(
    text: $fields['text'].orNull(($value) => $value.asString()),
    count: $fields['count'].orNull(($value) => $value.asInt()),
    ratio: $fields['ratio'].orNull(($value) => $value.asDouble()),
    amount: $fields['amount'].orNull(($value) => $value.asNum()),
    isOpen: $fields['isOpen'].orNull(($value) => $value.asBool()),
    time: $fields['time'].orNull(($value) => $value.asDateTime()),
    point: $fields['point'].orNull(($value) => $value.asGeoPoint()),
    bytes: $fields['bytes'].orNull(($value) => $value.asBlob()),
    reference: $fields['reference'].orNull(($value) => $value.asReference()),
    color: $fields['color'].orNull(($value) => $value.asEnum(Color.values)),
    city: $fields['city'].orNull(($value) => $value.asEnum(City.values)),
    place: $fields['place'].orNull(
      ($value) => $value.asModel(p.PlaceFireModel.fromFireMap),
    ),
    texts: $fields['texts'].orNull(
      ($value) => $value.asList(
        ($value) => $value.orNull(($value) => $value.asString()),
      ),
    ),
    numbers: $fields['numbers'].orNull(
      ($value) =>
          $value.asSet(($value) => $value.orNull(($value) => $value.asInt())),
    ),
    scores: $fields['scores'].orNull(
      ($value) => $value.asMap(
        ($value) => $value.orNull(($value) => $value.asDouble()),
      ),
    ),
    colors: $fields['colors'].orNull(
      ($value) => $value.asList(
        ($value) => $value.orNull(($value) => $value.asEnum(Color.values)),
      ),
    ),
    cities: $fields['cities'].orNull(
      ($value) => $value.asSet(
        ($value) => $value.orNull(($value) => $value.asEnum(City.values)),
      ),
    ),
    palette: $fields['palette'].orNull(
      ($value) => $value.asMap(
        ($value) => $value.orNull(($value) => $value.asEnum(Color.values)),
      ),
    ),
    places: $fields['places'].orNull(
      ($value) => $value.asList(
        ($value) => $value.orNull(
          ($value) => $value.asModel(p.PlaceFireModel.fromFireMap),
        ),
      ),
    ),
  );
}

Map<String, Object?> _$NothingToMap(Nothing $model) => {
  'text': $model.text,
  'count': $model.count,
  'ratio': $model.ratio,
  'amount': $model.amount,
  'isOpen': $model.isOpen,
  'time': $model.time,
  'point': $model.point,
  'bytes': $model.bytes,
  'reference': $model.reference,
  'color': switch ($model.color) {
    final $value? => EnumName($value).name,
    null => null,
  },
  'city': switch ($model.city) {
    final $value? => EnumName($value).name,
    null => null,
  },
  'place': switch ($model.place) {
    final $value? => p.PlaceFireModel($value).toFireMap(),
    null => null,
  },
  'texts': $model.texts,
  'numbers': $model.numbers?.toList(),
  'scores': $model.scores,
  'colors': $model.colors
      ?.map(
        ($value) => switch ($value) {
          final $value? => EnumName($value).name,
          null => null,
        },
      )
      .toList(),
  'cities': $model.cities
      ?.map(
        ($value) => switch ($value) {
          final $value? => EnumName($value).name,
          null => null,
        },
      )
      .toList(),
  'palette': $model.palette?.map(
    ($key, $value) => MapEntry($key, switch ($value) {
      final $value? => EnumName($value).name,
      null => null,
    }),
  ),
  'places': $model.places
      ?.map(
        ($value) => switch ($value) {
          final $value? => p.PlaceFireModel($value).toFireMap(),
          null => null,
        },
      )
      .toList(),
};

/// Stores the model inside of a document.
extension NothingFireModel on Nothing {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Nothing fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$NothingFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$NothingToMap(this);
}

@wonzyCodegenV1
Oddities _$OdditiesFromMap(
  Map<String, Object?> $map, [
  FireValueReader? $place,
]) {
  final $fields = FireMapReader('Oddities', $map, $place);
  return Oddities(
    null,
    $fields[r'price.in-$'].orNull(($value) => $value.asInt()),
    0,
    $fields['level'].orDefault(Oddities.lowest, ($value) => $value.asInt()),
    $fields["the owner's"].orDefault(const [
      'new',
    ], ($value) => $value.asList(($value) => $value.asString())),
    $fields['limit'].orDefault(
      3,
      ($value) => $value.orNull(($value) => $value.asInt()),
    ),
  );
}

Map<String, Object?> _$OdditiesToMap(Oddities $model) => {
  r'price.in-$': $model.price,
  'level': $model.level,
  "the owner's": $model.tags,
  'limit': $model.limit,
};

/// Stores the model inside of a document.
extension OdditiesFireModel on Oddities {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Oddities fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$OdditiesFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$OdditiesToMap(this);
}

@wonzyCodegenV1
Renamed _$RenamedFromMap(Map<String, Object?> $map, [FireValueReader? $place]) {
  final $fields = FireMapReader('Renamed', $map, $place);
  return Renamed(
    name: $fields['name'].orNull(($value) => $value.asString()),
    title: $fields['title'].orNull(($value) => $value.asString()),
  );
}

Map<String, Object?> _$RenamedToMap(Renamed $model) => {
  'name': $model.name,
  'title': $model.title,
};

/// Stores the model inside of a document.
extension RenamedFireModel on Renamed {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Renamed fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$RenamedFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$RenamedToMap(this);
}
