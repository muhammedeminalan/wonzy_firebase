// Code that must not compile. See typed_fields.dart.
//
// ignore_for_file: document_ignores

import '../codegen/models/club.dart';
import '../codegen/models/place.dart';

const fields = ClubFields();

final filters = <Object>[
  // ignore: argument_type_not_assignable
  fields.name.isEqualTo(1),
  // ignore: argument_type_not_assignable
  fields.name.isEqualTo(null),
  // ignore: argument_type_not_assignable
  fields.memberCount.isGreaterThan('5'),
  // ignore: argument_type_not_assignable
  fields.sport.isEqualTo('chess'),
  // ignore: argument_type_not_assignable
  fields.sport.isEqualTo(null),
  // ignore: argument_type_not_assignable
  fields.sport.isEqualTo(Zone.north),
  fields.secondSport.isEqualTo(null),
  // ignore: argument_type_not_assignable
  fields.openedAt.isLessThan('2030'),
  // ignore: list_element_type_not_assignable
  fields.tags.containsAny(['a', 1]),
  // ignore: argument_type_not_assignable
  fields.days.contains('chess'),

  // The fields of a map have types too, and the map itself has one.
  // ignore: argument_type_not_assignable
  fields.address.city.isEqualTo(1),
  // ignore: argument_type_not_assignable
  fields.address.place.zone.isEqualTo(Sport.chess),
  // ignore: argument_type_not_assignable
  fields.address.place.isEqualTo(null),
  // ignore: argument_type_not_assignable
  fields.address.isEqualTo(const Place(city: '')),
  fields.address.isEqualTo(null),

  // The id is no field, and what is not stored has no getter.
  // ignore: undefined_getter
  fields.id.isEqualTo('a'),
];
