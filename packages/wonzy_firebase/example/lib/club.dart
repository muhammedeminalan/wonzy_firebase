import 'package:flutter/foundation.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

/// A club of a school.
@immutable
final class Club {
  const Club({required this.name, this.id = '', this.members = 0});

  Club.fromDoc(FireDoc doc)
    : id = doc.id,
      name = doc.data['name']! as String,
      members = doc.data['members']! as int;

  final String id;
  final String name;
  final int members;

  Map<String, Object?> toMap() => {'name': name, 'members': members};
}

/// The collections of the app, in one place.
extension Collections on WonzyFire {
  SoftDeleteCollectionRef<Club> get clubs => SoftDeleteCollectionRef(
    this,
    path: 'clubs',
    fromDoc: Club.fromDoc,
    toMap: (club) => club.toMap(),
  );
}
