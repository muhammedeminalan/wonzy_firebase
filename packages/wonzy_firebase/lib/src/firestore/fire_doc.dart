import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';

/// The fields of a document as the SDK uses them.
typedef Json = Map<String, Object?>;

/// A document that was read, ready to be turned into a model.
@immutable
final class FireDoc {
  /// Creates a document, for example to test the function that parses it.
  const FireDoc({required this.id, required this.path, required this.data});

  /// The last part of [path].
  final String id;

  /// The full path, such as `clubs/a/posts/b`.
  final String path;

  /// The fields. Every time is a [DateTime] in UTC.
  ///
  /// `GeoPoint`, `Blob` and `DocumentReference` are the classes of
  /// `cloud_firestore`.
  final Map<String, Object?> data;

  @override
  String toString() => 'FireDoc($path)';
}

/// The document in [snapshot], or `null` when it does not exist.
FireDoc? docFrom(DocumentSnapshot<Json> snapshot) => switch (snapshot.data()) {
  null => null,
  final fields => FireDoc(
    id: snapshot.id,
    path: snapshot.reference.path,
    data: decodeFields(fields),
  ),
};

/// Converts what the SDK returned: every [Timestamp] becomes a [DateTime] in
/// UTC, also inside lists and maps.
Json decodeFields(Map<Object?, Object?> fields) => {
  for (final MapEntry(:key, :value) in fields.entries) '$key': _decode(value),
};

Object? _decode(Object? value) => switch (value) {
  Timestamp() => DateTime.fromMicrosecondsSinceEpoch(
    value.microsecondsSinceEpoch,
    isUtc: true,
  ),
  Map<Object?, Object?>() => decodeFields(value),
  List<Object?>() => [for (final item in value) _decode(item)],
  _ => value,
};
