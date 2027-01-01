import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'profile.g.dart';

enum Interest { chess, hiking, music }

/// The profile of a user, whose document id is the id of the account.
@FireCollection('users', accessor: 'profiles')
final class Profile {
  const Profile({
    required this.uid,
    required this.displayName,
    required this.birthday,
    this.photoUrl,
    this.interests = const {},
    this.home,
    this.settings = const ProfileSettings(),
    this.isOnline = false,
    this.createdAt,
    this.updatedAt,
  });

  @FireId()
  final String uid;
  @FireField(name: 'display_name')
  final String displayName;
  final DateTime birthday;
  @FireField(name: 'photo_url')
  final String? photoUrl;
  final Set<Interest> interests;
  final GeoPoint? home;
  final ProfileSettings settings;

  /// Known to the app only.
  @FireField(ignore: true)
  final bool isOnline;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

@FireModel()
final class ProfileSettings {
  const ProfileSettings({
    this.language = 'en',
    this.textScale = 1,
    this.mutedChats = const [],
  });

  final String language;
  final double textScale;
  final List<String> mutedChats;
}
