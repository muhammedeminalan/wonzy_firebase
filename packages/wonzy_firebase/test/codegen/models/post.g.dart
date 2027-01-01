// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'post.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
Post _$PostFromDoc(FireDoc $doc) {
  final $fields = FireMapReader('Post', $doc.data);
  return Post(id: $doc.id, title: $fields['title'].asString());
}

Map<String, Object?> _$PostToMap(Post $model) => {'title': $model.title};

/// The fields of [Post].
final class PostFields extends TypedFields {
  /// Creates the fields.
  const PostFields();

  /// [Post.title]
  FieldRef<String> get title => const FieldRef(['title']);
}

/// The collection of [Post].
final class PostCollection extends TypedCollection<Post, PostFields> {
  /// Creates the collection. A [cache] keeps single documents in memory.
  ///
  /// Throws an [ArgumentError] when an id cannot be the id of a document.
  PostCollection(super.fire, {required String clubId, super.cache})
    : super(
        path: 'clubs/{clubId}/posts',
        ids: {'clubId': clubId},
        fields: const PostFields(),
        fromDoc: _$PostFromDoc,
        toMap: _$PostToMap,
      );
}

/// The accessor of [PostCollection].
extension PostWonzyFire on WonzyFire {
  /// The collection of [Post], without a cache in memory.
  ///
  /// Throws an [ArgumentError] when an id cannot be the id of a document.
  PostCollection posts({required String clubId}) =>
      PostCollection(this, clubId: clubId);
}
