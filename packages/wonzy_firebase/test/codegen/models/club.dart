import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import 'place.dart';

part 'club.g.dart';

enum Sport { chess, rowing }

/// A collection with most kinds of fields.
@FireCollection('clubs', softDelete: true)
class Club {
  const Club({
    required this.id,
    required this.name,
    this.memberCount = 0,
    this.rating,
    this.sport = Sport.chess,
    this.secondSport,
    this.openedAt,
    this.website,
    this.tags = const [],
    this.days = const {},
    this.address,
    this.former = const [],
    this.hours = const {},
    this.owner,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  @FireField(name: 'member_count')
  final int memberCount;
  final double? rating;
  final Sport sport;
  final Sport? secondSport;
  final DateTime? openedAt;
  @FireField(name: 'web.site')
  final String? website;
  final List<String> tags;
  final Set<Sport?> days;
  final Address? address;
  final List<Address> former;
  final Map<String, Sport> hours;
  final DocumentReference<Map<String, dynamic>>? owner;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

/// The collection with the generated converters and fields.
TypedSoftDeleteCollection<Club, ClubFields> clubsOf(WonzyFire fire) =>
    TypedSoftDeleteCollection(
      fire,
      path: 'clubs',
      fields: const ClubFields(),
      fromDoc: _$ClubFromDoc,
      toMap: _$ClubToMap,
    );

/// A map in a document, with one more inside.
@FireModel()
class Address {
  const Address({
    required this.city,
    required this.place,
    this.street,
    this.sports = const [],
    this.previous,
  });

  final String city;
  final Place place;
  @FireField(name: 'street name')
  final String? street;
  final List<Sport> sports;
  final Address? previous;
}
