// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'club.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
Address _$AddressFromMap(Map<String, Object?> $map, [FireValueReader? $place]) {
  final $fields = FireMapReader('Address', $map, $place);
  return Address(
    city: $fields['city'].asString(),
    street: $fields['street'].orNull(($value) => $value.asString()),
  );
}

Map<String, Object?> _$AddressToMap(Address $model) => {
  'city': $model.city,
  'street': $model.street,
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

  /// [Address.street]
  FieldRef<String?> get street => FieldRef(pathOf('street'));
}

@wonzyCodegenV1
Club _$ClubFromDoc(FireDoc $doc) {
  final $fields = FireMapReader('Club', $doc.data);
  return Club(
    name: $fields['name'].asString(),
    id: $doc.id,
    sport: $fields['sport'].orDefault(
      Sport.chess,
      ($value) => $value.asEnum(Sport.values),
    ),
    memberCount: $fields['member_count'].orDefault(
      0,
      ($value) => $value.asInt(),
    ),
    rating: $fields['rating'].orNull(($value) => $value.asDouble()),
    tags: $fields['tags'].orDefault(
      const [],
      ($value) => $value.asList(($value) => $value.asString()),
    ),
    address: $fields['address'].orNull(
      ($value) => $value.asModel(AddressFireModel.fromFireMap),
    ),
    openedAt: $fields['openedAt'].orNull(($value) => $value.asDateTime()),
    createdAt: $fields['createdAt'].orNull(($value) => $value.asDateTime()),
  );
}

Map<String, Object?> _$ClubToMap(Club $model) => FieldRules.checked(
  'Club',
  const {
    'name': FieldRules(maxLength: 40, isNotEmpty: true),
    'member_count': FieldRules(min: 0),
  },
  {
    'name': $model.name,
    'sport': FireValueReader.nameOf($model.sport),
    'member_count': $model.memberCount,
    'rating': $model.rating,
    'tags': $model.tags,
    'address': switch ($model.address) {
      final $value? => AddressFireModel($value).toFireMap(),
      null => null,
    },
    'openedAt': $model.openedAt,
    'createdAt': $model.createdAt,
  },
);

/// The fields of [Club].
final class ClubFields extends TypedFields {
  /// Creates the fields.
  const ClubFields();

  /// [Club.name]
  FieldRef<String> get name => const FieldRef([
    'name',
  ], rules: FieldRules(maxLength: 40, isNotEmpty: true));

  /// [Club.sport]
  FieldRef<Sport> get sport =>
      const FieldRef(['sport'], encode: FireValueReader.nameOf);

  /// [Club.memberCount]
  FieldRef<int> get memberCount =>
      const FieldRef(['member_count'], rules: FieldRules(min: 0));

  /// [Club.rating]
  FieldRef<double?> get rating => const FieldRef(['rating']);

  /// [Club.tags]
  ListFieldRef<String, List<String>> get tags => ListFieldRef(const ['tags']);

  /// [Club.address]
  AddressFieldRef<Address?> get address => const AddressFieldRef(['address']);

  /// [Club.openedAt]
  FieldRef<DateTime?> get openedAt => const FieldRef(['openedAt']);

  /// [Club.createdAt]
  FieldRef<DateTime?> get createdAt => const FieldRef(['createdAt']);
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
ClubPost _$ClubPostFromDoc(FireDoc $doc) {
  final $fields = FireMapReader('ClubPost', $doc.data);
  return ClubPost(slug: $doc.id, title: $fields['title'].asString());
}

Map<String, Object?> _$ClubPostToMap(ClubPost $model) => {
  'title': $model.title,
};

/// The fields of [ClubPost].
final class ClubPostFields extends TypedFields {
  /// Creates the fields.
  const ClubPostFields();

  /// [ClubPost.title]
  FieldRef<String> get title => const FieldRef(['title']);
}

/// The collection of [ClubPost].
final class ClubPostCollection
    extends TypedCollection<ClubPost, ClubPostFields> {
  /// Creates the collection. A [cache] keeps single documents in memory.
  ///
  /// Throws an [ArgumentError] when an id cannot be the id of a document.
  ClubPostCollection(super.fire, {required String clubId, super.cache})
    : super(
        path: 'clubs/{clubId}/posts',
        ids: {'clubId': clubId},
        fields: const ClubPostFields(),
        fromDoc: _$ClubPostFromDoc,
        toMap: _$ClubPostToMap,
      );
}

/// The accessor of [ClubPostCollection].
extension ClubPostWonzyFire on WonzyFire {
  /// The collection of [ClubPost], without a cache in memory.
  ///
  /// Throws an [ArgumentError] when an id cannot be the id of a document.
  ClubPostCollection clubPosts({required String clubId}) =>
      ClubPostCollection(this, clubId: clubId);
}
