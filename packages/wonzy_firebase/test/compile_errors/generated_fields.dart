// Code that must not compile. See typed_fields.dart.
//
// ignore_for_file: document_ignores

import 'package:wonzy_firebase/wonzy_firebase.dart';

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

final changes = <Object>[
  // ignore: argument_type_not_assignable
  fields.name.set(1),
  // ignore: argument_type_not_assignable
  fields.sport.set('chess'),
  // ignore: argument_type_not_assignable
  fields.address.city.set(null),
  // ignore: argument_type_not_assignable
  fields.address.place.set(null),
  // ignore: argument_type_not_assignable
  fields.former.set(const {'city': 'Izmir'}),

  // Only a number can be added to, and an int stays one.
  // ignore: undefined_method
  fields.name.increment(1),
  // ignore: undefined_method
  fields.sport.increment(1),
  // ignore: argument_type_not_assignable
  fields.memberCount.increment(0.5),
  fields.rating.increment(0.5),

  // Only a list has items, and they have the type of the list.
  // ignore: undefined_method
  fields.name.arrayUnion(['a']),
  // ignore: undefined_method
  fields.hours.arrayUnion(['a']),
  // ignore: list_element_type_not_assignable
  fields.tags.arrayUnion([1]),
  // ignore: list_element_type_not_assignable
  fields.days.arrayRemove(['chess']),
  // ignore: list_element_type_not_assignable
  fields.former.arrayUnion([const Place(city: '')]),

  // Only a time can come from the server.
  // ignore: undefined_method
  fields.memberCount.serverTimestamp(),
  fields.openedAt.serverTimestamp(),
];
