// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
Profile _$ProfileFromDoc(FireDoc $doc) {
  final $fields = FireMapReader('Profile', $doc.data);
  return Profile(
    uid: $doc.id,
    displayName: $fields['display_name'].asString(),
    birthday: $fields['birthday'].asDateTime(),
    photoUrl: $fields['photo_url'].orNull(($value) => $value.asString()),
    interests: $fields['interests'].orDefault(
      const {},
      ($value) => $value.asSet(($value) => $value.asEnum(Interest.values)),
    ),
    home: $fields['home'].orNull(($value) => $value.asGeoPoint()),
    settings: $fields['settings'].orDefault(
      const ProfileSettings(),
      ($value) => $value.asModel(ProfileSettingsFireModel.fromFireMap),
    ),
    createdAt: $fields['createdAt'].orNull(($value) => $value.asDateTime()),
    updatedAt: $fields['updatedAt'].orNull(($value) => $value.asDateTime()),
  );
}

Map<String, Object?> _$ProfileToMap(Profile $model) => {
  'display_name': $model.displayName,
  'birthday': $model.birthday,
  'photo_url': $model.photoUrl,
  'interests': $model.interests.map(($value) => EnumName($value).name).toList(),
  'home': $model.home,
  'settings': ProfileSettingsFireModel($model.settings).toFireMap(),
  'createdAt': $model.createdAt,
  'updatedAt': $model.updatedAt,
};

/// The fields of [Profile].
final class ProfileFields extends TypedFields {
  /// Creates the fields.
  const ProfileFields();

  /// [Profile.displayName]
  FieldRef<String> get displayName => const FieldRef(['display_name']);

  /// [Profile.birthday]
  FieldRef<DateTime> get birthday => const FieldRef(['birthday']);

  /// [Profile.photoUrl]
  FieldRef<String?> get photoUrl => const FieldRef(['photo_url']);

  /// [Profile.interests]
  ListFieldRef<Interest, Set<Interest>> get interests => ListFieldRef(const [
    'interests',
  ], encodeItem: ($value) => EnumName($value).name);

  /// [Profile.home]
  FieldRef<GeoPoint?> get home => const FieldRef(['home']);

  /// [Profile.settings]
  ProfileSettingsFieldRef<ProfileSettings> get settings =>
      const ProfileSettingsFieldRef(['settings']);

  /// [Profile.createdAt]
  FieldRef<DateTime?> get createdAt => const FieldRef(['createdAt']);

  /// [Profile.updatedAt]
  FieldRef<DateTime?> get updatedAt => const FieldRef(['updatedAt']);
}

/// The collection of [Profile].
final class ProfileCollection extends TypedCollection<Profile, ProfileFields> {
  /// Creates the collection. A [cache] keeps single documents in memory.
  ProfileCollection(super.fire, {super.cache})
    : super(
        path: 'users',
        fields: const ProfileFields(),
        fromDoc: _$ProfileFromDoc,
        toMap: _$ProfileToMap,
      );
}

/// The accessor of [ProfileCollection].
extension ProfileWonzyFire on WonzyFire {
  /// The collection of [Profile], without a cache in memory.
  ProfileCollection get profiles => ProfileCollection(this);
}

@wonzyCodegenV1
ProfileSettings _$ProfileSettingsFromMap(
  Map<String, Object?> $map, [
  FireValueReader? $place,
]) {
  final $fields = FireMapReader('ProfileSettings', $map, $place);
  return ProfileSettings(
    language: $fields['language'].orDefault(
      'en',
      ($value) => $value.asString(),
    ),
    textScale: $fields['textScale'].orDefault(1, ($value) => $value.asDouble()),
    mutedChats: $fields['mutedChats'].orDefault(
      const [],
      ($value) => $value.asList(($value) => $value.asString()),
    ),
  );
}

Map<String, Object?> _$ProfileSettingsToMap(ProfileSettings $model) => {
  'language': $model.language,
  'textScale': $model.textScale,
  'mutedChats': $model.mutedChats,
};

/// Stores the model inside of a document.
extension ProfileSettingsFireModel on ProfileSettings {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static ProfileSettings fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$ProfileSettingsFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$ProfileSettingsToMap(this);
}

/// The fields of [ProfileSettings] inside of a document.
final class ProfileSettingsFieldRef<V extends ProfileSettings?>
    extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const ProfileSettingsFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(ProfileSettings? $value) =>
      $value == null ? null : _$ProfileSettingsToMap($value);

  /// [ProfileSettings.language]
  FieldRef<String> get language => FieldRef(pathOf('language'));

  /// [ProfileSettings.textScale]
  FieldRef<double> get textScale => FieldRef(pathOf('textScale'));

  /// [ProfileSettings.mutedChats]
  ListFieldRef<String, List<String>> get mutedChats =>
      ListFieldRef(pathOf('mutedChats'));
}
