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
    memberCount: $fields['memberCount'].asInt(),
  );
}

Map<String, Object?> _$ClubToMap(Club $model) => {
  'name': $model.name,
  'memberCount': $model.memberCount,
};

/// The fields of [Club].
final class ClubFields extends TypedFields {
  /// Creates the fields.
  const ClubFields();

  /// [Club.name]
  FieldRef<String> get name => const FieldRef(['name']);

  /// [Club.memberCount]
  FieldRef<int> get memberCount => const FieldRef(['memberCount']);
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
