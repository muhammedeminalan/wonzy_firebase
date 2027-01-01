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

/// The fields of [Everything] inside of a document.
final class EverythingFieldRef<V extends Everything?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const EverythingFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(Everything? $value) =>
      $value == null ? null : _$EverythingToMap($value);

  /// [Everything.text]
  FieldRef<String> get text => FieldRef(pathOf('text'));

  /// [Everything.count]
  FieldRef<int> get count => FieldRef(pathOf('count'));

  /// [Everything.ratio]
  FieldRef<double> get ratio => FieldRef(pathOf('ratio'));

  /// [Everything.amount]
  FieldRef<num> get amount => FieldRef(pathOf('amount'));

  /// [Everything.isOpen]
  FieldRef<bool> get isOpen => FieldRef(pathOf('isOpen'));

  /// [Everything.time]
  FieldRef<DateTime> get time => FieldRef(pathOf('time'));

  /// [Everything.point]
  FieldRef<GeoPoint> get point => FieldRef(pathOf('point'));

  /// [Everything.bytes]
  FieldRef<Blob> get bytes => FieldRef(pathOf('bytes'));

  /// [Everything.reference]
  FieldRef<DocumentReference<Map<String, Object?>>> get reference =>
      FieldRef(pathOf('reference'));

  /// [Everything.color]
  FieldRef<Color> get color =>
      FieldRef(pathOf('color'), encode: ($value) => EnumName($value).name);

  /// [Everything.city]
  FieldRef<City> get city =>
      FieldRef(pathOf('city'), encode: ($value) => EnumName($value).name);

  /// [Everything.place]
  p.PlaceFieldRef<p.Place> get place => p.PlaceFieldRef(pathOf('place'));

  /// [Everything.texts]
  ListFieldRef<String, List<String>> get texts => ListFieldRef(pathOf('texts'));

  /// [Everything.numbers]
  ListFieldRef<int, Set<int>> get numbers => ListFieldRef(pathOf('numbers'));

  /// [Everything.scores]
  FieldRef<Map<String, double>> get scores => FieldRef(pathOf('scores'));

  /// [Everything.colors]
  ListFieldRef<Color, List<Color>> get colors => ListFieldRef(
    pathOf('colors'),
    encodeItem: ($value) => EnumName($value).name,
  );

  /// [Everything.cities]
  ListFieldRef<City, Set<City>> get cities => ListFieldRef(
    pathOf('cities'),
    encodeItem: ($value) => EnumName($value).name,
  );

  /// [Everything.palette]
  FieldRef<Map<String, Color>> get palette => FieldRef(
    pathOf('palette'),
    encode: ($value) =>
        $value.map(($key, $value) => MapEntry($key, EnumName($value).name)),
  );

  /// [Everything.places]
  ListFieldRef<p.Place, List<p.Place>> get places => ListFieldRef(
    pathOf('places'),
    encodeItem: ($value) => p.PlaceFireModel($value).toFireMap(),
  );

  /// [Everything.deep]
  FieldRef<Map<String, List<Map<String, Set<DateTime?>>?>>> get deep =>
      FieldRef(
        pathOf('deep'),
        encode: ($value) => $value.map(
          ($key, $value) => MapEntry(
            $key,
            $value
                .map(
                  ($value) => $value?.map(
                    ($key, $value) => MapEntry($key, $value.toList()),
                  ),
                )
                .toList(),
          ),
        ),
      );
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

/// The fields of [Nothing] inside of a document.
final class NothingFieldRef<V extends Nothing?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const NothingFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(Nothing? $value) =>
      $value == null ? null : _$NothingToMap($value);

  /// [Nothing.text]
  FieldRef<String?> get text => FieldRef(pathOf('text'));

  /// [Nothing.count]
  FieldRef<int?> get count => FieldRef(pathOf('count'));

  /// [Nothing.ratio]
  FieldRef<double?> get ratio => FieldRef(pathOf('ratio'));

  /// [Nothing.amount]
  FieldRef<num?> get amount => FieldRef(pathOf('amount'));

  /// [Nothing.isOpen]
  FieldRef<bool?> get isOpen => FieldRef(pathOf('isOpen'));

  /// [Nothing.time]
  FieldRef<DateTime?> get time => FieldRef(pathOf('time'));

  /// [Nothing.point]
  FieldRef<GeoPoint?> get point => FieldRef(pathOf('point'));

  /// [Nothing.bytes]
  FieldRef<Blob?> get bytes => FieldRef(pathOf('bytes'));

  /// [Nothing.reference]
  FieldRef<DocumentReference<Map<String, Object?>>?> get reference =>
      FieldRef(pathOf('reference'));

  /// [Nothing.color]
  FieldRef<Color?> get color =>
      FieldRef(pathOf('color'), encode: ($value) => EnumName($value!).name);

  /// [Nothing.city]
  FieldRef<City?> get city =>
      FieldRef(pathOf('city'), encode: ($value) => EnumName($value!).name);

  /// [Nothing.place]
  p.PlaceFieldRef<p.Place?> get place => p.PlaceFieldRef(pathOf('place'));

  /// [Nothing.texts]
  ListFieldRef<String?, List<String?>?> get texts =>
      ListFieldRef(pathOf('texts'));

  /// [Nothing.numbers]
  ListFieldRef<int?, Set<int?>?> get numbers => ListFieldRef(pathOf('numbers'));

  /// [Nothing.scores]
  FieldRef<Map<String, double?>?> get scores => FieldRef(pathOf('scores'));

  /// [Nothing.colors]
  ListFieldRef<Color?, List<Color?>?> get colors => ListFieldRef(
    pathOf('colors'),
    encodeItem: ($value) => EnumName($value!).name,
  );

  /// [Nothing.cities]
  ListFieldRef<City?, Set<City?>?> get cities => ListFieldRef(
    pathOf('cities'),
    encodeItem: ($value) => EnumName($value!).name,
  );

  /// [Nothing.palette]
  FieldRef<Map<String, Color?>?> get palette => FieldRef(
    pathOf('palette'),
    encode: ($value) => $value!.map(
      ($key, $value) => MapEntry($key, switch ($value) {
        final $value? => EnumName($value).name,
        null => null,
      }),
    ),
  );

  /// [Nothing.places]
  ListFieldRef<p.Place?, List<p.Place?>?> get places => ListFieldRef(
    pathOf('places'),
    encodeItem: ($value) => p.PlaceFireModel($value!).toFireMap(),
  );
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

/// The fields of [Oddities] inside of a document.
final class OdditiesFieldRef<V extends Oddities?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const OdditiesFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(Oddities? $value) =>
      $value == null ? null : _$OdditiesToMap($value);

  /// [Oddities.price]
  FieldRef<int?> get price => FieldRef(pathOf(r'price.in-$'));

  /// [Oddities.level]
  FieldRef<int> get level => FieldRef(pathOf('level'));

  /// [Oddities.tags]
  ListFieldRef<String, List<String>> get tags =>
      ListFieldRef(pathOf("the owner's"));

  /// [Oddities.limit]
  FieldRef<int?> get limit => FieldRef(pathOf('limit'));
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

/// The fields of [Renamed] inside of a document.
final class RenamedFieldRef<V extends Renamed?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const RenamedFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(Renamed? $value) =>
      $value == null ? null : _$RenamedToMap($value);

  /// [Renamed.name]
  FieldRef<String?> get name => FieldRef(pathOf('name'));

  /// [Renamed.title]
  FieldRef<String?> get title => FieldRef(pathOf('title'));
}
