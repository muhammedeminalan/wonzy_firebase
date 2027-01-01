// The classes that doc/models.md shows. They have no comments of their own.

import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'club.g.dart';

enum Sport { chess, football, swimming }

@FireModel()
class Address {
  const Address({required this.city, this.street});

  final String city;
  final String? street;
}

@FireCollection('clubs', softDelete: true)
class Club {
  const Club({
    required this.name,
    this.id = '',
    this.sport = Sport.chess,
    this.memberCount = 0,
    this.rating,
    this.tags = const [],
    this.address,
    this.openedAt,
    this.createdAt,
  });

  final String id;
  @NotEmpty()
  @MaxLength(40)
  final String name;
  final Sport sport;
  @Min(0)
  @FireField(name: 'member_count')
  final int memberCount;
  final double? rating;
  final List<String> tags;
  final Address? address;
  final DateTime? openedAt;
  final DateTime? createdAt;
}

@FireCollection('clubs/{clubId}/posts', accessor: 'clubPosts')
class ClubPost {
  const ClubPost({required this.slug, required this.title});

  @FireId()
  final String slug;
  final String title;
}
