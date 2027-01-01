import 'dart:convert';

/// Makes plain JSON of [value], in the way of [jsonEncode].
///
/// The SDKs do not agree on what else they take. A list of bytes inside a map
/// fails on Apple platforms and becomes an object on the web, and a number that
/// is not finite even ends the app on Apple platforms. Going through text gives
/// all of them the same.
///
/// Throws what [jsonEncode] throws, and what reading [value] throws: a list
/// made with `cast` checks its elements only now.
Object? toPlainJson(Object? value) => jsonDecode(jsonEncode(value));

/// Says what was wrong when `encode` or [toPlainJson] threw [error].
///
/// Without the value and without the keys around it, which can be data of the
/// user.
String describeEncodeError(Object error) => switch (error) {
  JsonCyclicError() => 'encode returned a value that contains itself',
  JsonUnsupportedObjectError(unsupportedObject: num()) =>
    'encode returned a number that is not finite',
  JsonUnsupportedObjectError(unsupportedObject: Map()) =>
    'encode returned a map with a key that is not a String',
  JsonUnsupportedObjectError(:final unsupportedObject) =>
    'encode returned a ${unsupportedObject.runtimeType}, which JSON does not '
        'have',
  _ => 'encode threw ${describeError(error)}',
};

/// Describes what a callback threw, without data of the user. An error of the
/// wrong type is by far the most common one, so its types are named.
String describeError(Object error) {
  if (error is! TypeError) return 'a ${error.runtimeType}';
  // Only the types: on the web the text begins with the value.
  final types = RegExp(
    "type '[^']*' is not a subtype of type '[^']*'",
  ).stringMatch('$error');
  return types == null ? 'a TypeError' : 'a TypeError: $types';
}

/// Gives every map in [value] keys of the type [String].
///
/// The SDK does that for an answer, but not for the details of an error.
Object? withStringKeys(Object? value) => switch (value) {
  List() => [for (final element in value) withStringKeys(element)],
  Map() => <String, Object?>{
    for (final MapEntry(:key, value: element) in value.entries)
      '$key': withStringKeys(element),
  },
  _ => value,
};
