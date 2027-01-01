import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'post.g.dart';

/// A subcollection with the accessor that its path gives it.
@FireCollection('clubs/{clubId}/posts')
class Post {
  const Post({required this.id, required this.title});

  @FireId()
  final String id;
  final String title;
}
