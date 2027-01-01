// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'club.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
Club _$ClubFromDoc(FireDoc $doc) {
  final $fields = FireMapReader('Club', $doc.data);
  return Club(
    id: $doc.id,
    name: $fields['name'].asString(),
    memberCount: $fields['member_count'].orDefault(
      0,
      ($value) => $value.asInt(),
    ),
    rating: $fields['rating'].orNull(($value) => $value.asDouble()),
    sport: $fields['sport'].orDefault(
      Sport.chess,
      ($value) => $value.asEnum(Sport.values),
    ),
    secondSport: $fields['secondSport'].orNull(
      ($value) => $value.asEnum(Sport.values),
    ),
    openedAt: $fields['openedAt'].orNull(($value) => $value.asDateTime()),
    website: $fields['web.site'].orNull(($value) => $value.asString()),
    tags: $fields['tags'].orDefault(
      const [],
      ($value) => $value.asList(($value) => $value.asString()),
    ),
    days: $fields['days'].orDefault(
      const {},
      ($value) => $value.asSet(
        ($value) => $value.orNull(($value) => $value.asEnum(Sport.values)),
      ),
    ),
    address: $fields['address'].orNull(
      ($value) => $value.asModel(AddressFireModel.fromFireMap),
    ),
    former: $fields['former'].orDefault(
      const [],
      ($value) => $value.asList(
        ($value) => $value.asModel(AddressFireModel.fromFireMap),
      ),
    ),
    hours: $fields['hours'].orDefault(
      const {},
      ($value) => $value.asMap(($value) => $value.asEnum(Sport.values)),
    ),
    owner: $fields['owner'].orNull(($value) => $value.asReference()),
    createdAt: $fields['createdAt'].orNull(($value) => $value.asDateTime()),
    updatedAt: $fields['updatedAt'].orNull(($value) => $value.asDateTime()),
  );
}

Map<String, Object?> _$ClubToMap(Club $model) => {
  'name': $model.name,
  'member_count': $model.memberCount,
  'rating': $model.rating,
  'sport': EnumName($model.sport).name,
  'secondSport': switch ($model.secondSport) {
    final $value? => EnumName($value).name,
    null => null,
  },
  'openedAt': $model.openedAt,
  'web.site': $model.website,
  'tags': $model.tags,
  'days': $model.days
      .map(
        ($value) => switch ($value) {
          final $value? => EnumName($value).name,
          null => null,
        },
      )
      .toList(),
  'address': switch ($model.address) {
    final $value? => AddressFireModel($value).toFireMap(),
    null => null,
  },
  'former': $model.former
      .map(($value) => AddressFireModel($value).toFireMap())
      .toList(),
  'hours': $model.hours.map(
    ($key, $value) => MapEntry($key, EnumName($value).name),
  ),
  'owner': $model.owner,
  'createdAt': $model.createdAt,
  'updatedAt': $model.updatedAt,
};

/// The fields of [Club].
final class ClubFields extends TypedFields {
  /// Creates the fields.
  const ClubFields();

  /// [Club.name]
  FieldRef<String> get name => const FieldRef(['name']);

  /// [Club.memberCount]
  FieldRef<int> get memberCount => const FieldRef(['member_count']);

  /// [Club.rating]
  FieldRef<double?> get rating => const FieldRef(['rating']);

  /// [Club.sport]
  FieldRef<Sport> get sport =>
      FieldRef(const ['sport'], encode: ($value) => EnumName($value).name);

  /// [Club.secondSport]
  FieldRef<Sport?> get secondSport => FieldRef(const [
    'secondSport',
  ], encode: ($value) => EnumName($value!).name);

  /// [Club.openedAt]
  FieldRef<DateTime?> get openedAt => const FieldRef(['openedAt']);

  /// [Club.website]
  FieldRef<String?> get website => const FieldRef(['web.site']);

  /// [Club.tags]
  ListFieldRef<String, List<String>> get tags => ListFieldRef(const ['tags']);

  /// [Club.days]
  ListFieldRef<Sport?, Set<Sport?>> get days => ListFieldRef(const [
    'days',
  ], encodeItem: ($value) => EnumName($value!).name);

  /// [Club.address]
  AddressFieldRef<Address?> get address => const AddressFieldRef(['address']);

  /// [Club.former]
  ListFieldRef<Address, List<Address>> get former => ListFieldRef(const [
    'former',
  ], encodeItem: ($value) => AddressFireModel($value).toFireMap());

  /// [Club.hours]
  FieldRef<Map<String, Sport>> get hours => FieldRef(
    const ['hours'],
    encode: ($value) =>
        $value.map(($key, $value) => MapEntry($key, EnumName($value).name)),
  );

  /// [Club.owner]
  FieldRef<DocumentReference<Map<String, Object?>>?> get owner =>
      const FieldRef(['owner']);

  /// [Club.createdAt]
  FieldRef<DateTime?> get createdAt => const FieldRef(['createdAt']);

  /// [Club.updatedAt]
  FieldRef<DateTime?> get updatedAt => const FieldRef(['updatedAt']);
}

/// The collection of [Club].
final class ClubCollection extends TypedSoftDeleteCollection<Club, ClubFields> {
  /// Creates the collection. A [cache] keeps single documents in memory.
  ClubCollection(super.fire, {super.cache})
    : super(
        path: 'clubs',
        fields: const ClubFields(),
        fromDoc: _$ClubFromDoc,
        toMap: _$ClubToMap,
      );
}

/// The accessor of [ClubCollection].
extension ClubWonzyFire on WonzyFire {
  /// The collection of [Club], without a cache in memory.
  ClubCollection get clubs => ClubCollection(this);
}

@wonzyCodegenV1
Address _$AddressFromMap(Map<String, Object?> $map, [FireValueReader? $place]) {
  final $fields = FireMapReader('Address', $map, $place);
  return Address(
    city: $fields['city'].asString(),
    place: $fields['place'].asModel(PlaceFireModel.fromFireMap),
    street: $fields['street name'].orNull(($value) => $value.asString()),
    sports: $fields['sports'].orDefault(
      const [],
      ($value) => $value.asList(($value) => $value.asEnum(Sport.values)),
    ),
    previous: $fields['previous'].orNull(
      ($value) => $value.asModel(AddressFireModel.fromFireMap),
    ),
  );
}

Map<String, Object?> _$AddressToMap(Address $model) => {
  'city': $model.city,
  'place': PlaceFireModel($model.place).toFireMap(),
  'street name': $model.street,
  'sports': $model.sports.map(($value) => EnumName($value).name).toList(),
  'previous': switch ($model.previous) {
    final $value? => AddressFireModel($value).toFireMap(),
    null => null,
  },
};

/// Stores the model inside of a document.
extension AddressFireModel on Address {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Address fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$AddressFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$AddressToMap(this);
}

/// The fields of [Address] inside of a document.
final class AddressFieldRef<V extends Address?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const AddressFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(Address? $value) =>
      $value == null ? null : _$AddressToMap($value);

  /// [Address.city]
  FieldRef<String> get city => FieldRef(pathOf('city'));

  /// [Address.place]
  PlaceFieldRef<Place> get place => PlaceFieldRef(pathOf('place'));

  /// [Address.street]
  FieldRef<String?> get street => FieldRef(pathOf('street name'));

  /// [Address.sports]
  ListFieldRef<Sport, List<Sport>> get sports => ListFieldRef(
    pathOf('sports'),
    encodeItem: ($value) => EnumName($value).name,
  );

  /// [Address.previous]
  AddressFieldRef<Address?> get previous => AddressFieldRef(pathOf('previous'));
}
