import 'dart:convert';

import 'package:wonzy_firebase_database/src/database_error.dart';

/// Keys and values that the database takes.
///
/// They are checked here because the SDKs do not return an error for a wrong
/// one: on Apple platforms the app stops with an exception that Dart never
/// sees, and on Android an update does the same.
///
/// The rules are https://firebase.google.com/docs/database/usage/limits. The
/// SDKs of Android and the web count the 768 bytes for the whole path, so this
/// does too.
const _maxBytes = 768;
const _maxDepth = 32;
final _forbidden = RegExp(r'[.#$\[\]/\x00-\x1F\x7F]');

/// Whether [key] can be a key: a text that is not empty, without `.`, `#`, `$`,
/// `[`, `]`, `/` and control characters.
///
/// For a key that comes from outside of the app, such as a link or a QR code.
bool isDatabaseKey(String key) => key.isNotEmpty && !key.contains(_forbidden);

/// Whether every part of [path] is a key, and it is not too long or too deep.
bool isDatabasePath(String path) =>
    path.split('/').every(isDatabaseKey) &&
    utf8.encode(path).length < _maxBytes &&
    '/'.allMatches(path).length < _maxDepth;

/// Fills the names in braces of [path] with [keys].
///
/// Throws an [ArgumentError] when the result is not a path.
String fillPath(String path, Map<String, String> keys) {
  final unused = {...keys.keys};
  final segments = [
    for (final segment in path.split('/'))
      if (segment.startsWith('{') && segment.endsWith('}'))
        _keyFor(segment.substring(1, segment.length - 1), keys, unused)
      else
        segment,
  ];
  final filled = segments.join('/');
  if (!isDatabasePath(filled)) {
    throw ArgumentError.value(path, 'path', 'not a path of the database');
  }
  if (unused.isNotEmpty) {
    throw ArgumentError.value(keys, 'keys', 'not in "$path": $unused');
  }
  return filled;
}

String _keyFor(String name, Map<String, String> keys, Set<String> unused) {
  unused.remove(name);
  final key = keys[name];
  if (key == null || !isDatabaseKey(key)) {
    throw ArgumentError.value(key, name, 'not a key of the database');
  }
  return key;
}

/// Throws a [DatabaseError] when [path] cannot be one.
void checkPath(String path) {
  if (!isDatabasePath(path)) {
    throw _invalid('This is not a path of the database.', path);
  }
}

/// Throws a [DatabaseError] when [value] cannot be stored at [path].
void checkValue(Object? value, String path) {
  switch (value) {
    case null || bool() || String():
      return;
    case num():
      if (!value.isFinite) throw _invalid('$value cannot be stored.', path);
    case List<Object?>():
      for (final (index, item) in value.indexed) {
        checkValue(item, '$path/$index');
      }
    case Map<Object?, Object?>():
      // What ServerValue of the SDK is made of.
      if (value.length == 1 && value.containsKey('.sv')) return;
      for (final MapEntry(:key, value: item) in value.entries) {
        if (key is! String) {
          throw _invalid('A key is a ${key.runtimeType}, not a String.', path);
        }
        final child = '$path/$key';
        // The path of the parent is fine already.
        if (!isDatabaseKey(key) || !isDatabasePath(child)) {
          // Without the key, which can be an e-mail address.
          throw _invalid(
            'A field cannot be a key, or its path is too long.',
            path,
          );
        }
        checkValue(item, child);
      }
    default:
      throw _invalid(
        'A ${value.runtimeType} cannot be stored. The database has bool, num, '
        'String, List and Map. Store a time as milliseconds.',
        path,
      );
  }
}

/// Checks [changes], from paths to values, of the place at [parent]. `null` is
/// the root.
///
/// Throws a [DatabaseError] when there is none, when one is wrong, or when one
/// is inside of another.
void checkChanges(Map<String, Object?> changes, {String? parent}) {
  if (changes.isEmpty) throw _invalid('There is no change.', parent);
  for (final MapEntry(key: path, :value) in changes.entries) {
    final full = parent == null ? path : '$parent/$path';
    checkPath(full);
    checkValue(value, full);
    for (
      var end = path.lastIndexOf('/');
      end > 0;
      end = path.lastIndexOf('/', end - 1)
    ) {
      final above = path.substring(0, end);
      if (changes.containsKey(above)) {
        throw _invalid('Another change covers this one: "$above".', full);
      }
    }
  }
}

DatabaseError _invalid(String message, String? path) => DatabaseError(
  DatabaseErrorCode.invalidArgument,
  message: message,
  path: path,
);
