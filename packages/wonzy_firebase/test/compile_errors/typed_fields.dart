// Code that must not compile. It is never run: the analyzer reads it with the
// rest, and every error that is expected here is ignored. When a line starts to
// compile, its comment is unnecessary, which is reported and fails the gate.
//
// ignore_for_file: document_ignores

import 'package:wonzy_firebase/firestore.dart';

const count = FieldRef<int>(['count']);
const share = FieldRef<double?>(['share']);
const name = FieldRef<String>(['name']);
const at = FieldRef<DateTime>(['at']);
final tags = ListFieldRef<String, List<String>>(const ['tags']);

final wrong = <Object>[
  // The type of a value is the type of the field.
  // ignore: argument_type_not_assignable
  count.isEqualTo('1'),
  // ignore: argument_type_not_assignable
  count.isGreaterThan(1.5),
  // ignore: list_element_type_not_assignable
  count.isIn([1, '2']),
  // ignore: argument_type_not_assignable
  name.isNotEqualTo(1),
  // ignore: argument_type_not_assignable
  name.isEqualTo(null),
  // ignore: argument_type_not_assignable
  at.isLessThan('2030'),
  // ignore: argument_type_not_assignable
  tags.contains(1),

  // Only a list has items.
  // ignore: undefined_method
  name.contains('a'),
  // ignore: undefined_method
  name.arrayUnion(['a']),
  // ignore: list_element_type_not_assignable
  tags.arrayUnion([1]),
  // ignore: list_element_type_not_assignable
  tags.arrayRemove([1]),

  // Only a number can be added to, and an int stays one.
  // ignore: undefined_method
  name.increment(1),
  // ignore: argument_type_not_assignable
  count.increment(0.5),
  share.increment(0.5),

  // Only a time can come from the server.
  // ignore: undefined_method
  count.serverTimestamp(),

  // A change has the type of the field.
  // ignore: argument_type_not_assignable
  count.set('1'),
  // ignore: argument_type_not_assignable
  name.set(null),
  share.set(null),
];
