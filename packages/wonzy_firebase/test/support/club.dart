import 'package:flutter/foundation.dart';
import 'package:wonzy_firebase/firestore.dart';

/// A model that somebody wrote by hand.
@immutable
final class Club {
  const Club({
    required this.name,
    this.id = '',
    this.members = 0,
    this.tags = const [],
  });

  Club.fromDoc(FireDoc doc)
    : id = doc.id,
      name = doc.data['name']! as String,
      members = doc.data['members']! as int,
      tags = (doc.data['tags']! as List<Object?>).cast();

  final String id;
  final String name;
  final int members;
  final List<String> tags;

  Map<String, Object?> toMap() => {
    'name': name,
    'members': members,
    'tags': tags,
  };

  @override
  bool operator ==(Object other) =>
      other is Club &&
      other.id == id &&
      other.name == name &&
      other.members == members &&
      listEquals(other.tags, tags);

  @override
  int get hashCode => Object.hash(id, name, members, Object.hashAll(tags));

  @override
  String toString() => 'Club($id, $name, $members, $tags)';
}
