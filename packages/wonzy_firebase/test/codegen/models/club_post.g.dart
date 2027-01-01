// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'club_post.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
ClubPost _$ClubPostFromDoc(FireDoc $doc) {
  final $fields = FireMapReader('ClubPost', $doc.data);
  return ClubPost(
    slug: $doc.id,
    text: $fields['text'].asString(),
    sport: $fields['sport'].orNull(($value) => $value.asEnum(Sport.values)),
    createdAt: $fields['createdAt'].orNull(($value) => $value.asDateTime()),
    isDeleted: $fields['isDeleted'].orDefault(
      false,
      ($value) => $value.asBool(),
    ),
  );
}

Map<String, Object?> _$ClubPostToMap(ClubPost $model) => {
  'text': $model.text,
  'sport': switch ($model.sport) {
    final $value? => EnumName($value).name,
    null => null,
  },
  'createdAt': $model.createdAt,
  'isDeleted': $model.isDeleted,
};

/// The fields of [ClubPost].
final class ClubPostFields extends TypedFields {
  /// Creates the fields.
  const ClubPostFields();

  /// [ClubPost.text]
  FieldRef<String> get text => const FieldRef(['text']);

  /// [ClubPost.sport]
  FieldRef<Sport?> get sport =>
      FieldRef(const ['sport'], encode: ($value) => EnumName($value!).name);

  /// [ClubPost.createdAt]
  FieldRef<DateTime?> get createdAt => const FieldRef(['createdAt']);

  /// [ClubPost.isDeleted]
  FieldRef<bool> get isDeleted => const FieldRef(['isDeleted']);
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
