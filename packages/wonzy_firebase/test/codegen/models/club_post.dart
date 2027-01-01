import 'package:wonzy_firebase/wonzy_firebase.dart';

import 'club.dart';

part 'club_post.g.dart';

/// A subcollection, without soft delete.
@FireCollection('clubs/{clubId}/posts', accessor: 'clubPosts')
class ClubPost {
  const ClubPost({
    required this.slug,
    required this.text,
    this.sport,
    this.createdAt,
    this.isDeleted = false,
  });

  @FireId()
  final String slug;
  final String text;
  final Sport? sport;
  final DateTime? createdAt;

  /// Without soft delete this is a field like any other.
  final bool isDeleted;
}
