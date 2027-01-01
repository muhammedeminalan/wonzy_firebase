// Code that must not compile. See typed_fields.dart.
//
// ignore_for_file: document_ignores

import 'package:wonzy_firebase/wonzy_firebase.dart';

import '../codegen/models/club.dart';
import '../codegen/models/club_post.dart';

List<Object> wrong(WonzyFire fire, Club club) => [
  // The ids of a subcollection are required and have names.
  // ignore: missing_required_argument
  fire.clubPosts(),
  // ignore: missing_required_argument, extra_positional_arguments_could_be_named
  fire.clubPosts('a'),
  // ignore: undefined_named_parameter
  fire.clubPosts(clubId: 'a', postId: 'b'),

  // Only documents of the model go into its collection.
  // ignore: argument_type_not_assignable
  fire.clubPosts(clubId: 'a').add(club),
  fire.clubs.add(club),

  // Without soft delete there is nothing to restore.
  // ignore: undefined_method
  fire.clubPosts(clubId: 'a').softDelete('b', actorId: 'c'),
  // ignore: undefined_method
  fire.clubPosts(clubId: 'a').restore('b'),
  fire.clubs.restore('b'),
];
