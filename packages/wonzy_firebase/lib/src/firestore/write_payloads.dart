import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/meta_fields.dart';

/// Builds what a write sends: the fields of the caller and the meta fields.
///
/// Throws a [FirestoreError] for input that cannot be right. Call it inside a
/// guarded call, which turns that into a failure before anything is sent.
final class WritePayloads {
  /// Creates the payloads of one collection.
  const WritePayloads(this._meta, {required bool softDelete})
    : _softDelete = softDelete;

  final MetaPayloads _meta;
  final bool _softDelete;

  /// For a document that is written as a whole.
  ///
  /// Meta fields in [fields] are ignored: a model that was read before has
  /// them, and only this package writes them.
  Json create(Json fields) => {
    for (final MapEntry(:key, :value) in fields.entries)
      if (!_isMeta(key)) key: encodeValue(value),
    ..._meta.create(softDelete: _softDelete),
  };

  /// For a change of some fields of an existing document.
  ///
  /// A key is a path such as `address.city`, or a [FieldPath].
  Map<Object, Object?> update(Map<Object, Object?> changes) {
    if (changes.isEmpty) {
      throw const FirestoreError(
        FirestoreErrorCode.invalidArgument,
        message: 'There is no field to update.',
      );
    }
    final payload = <Object, Object?>{};
    for (final MapEntry(:key, :value) in changes.entries) {
      final field = switch (key) {
        FieldPath(:final components) => components.first,
        _ => '$key'.split('.').first,
      };
      if (_isMeta(field)) {
        throw FirestoreError(
          FirestoreErrorCode.invalidArgument,
          message: 'The field "$field" is written automatically.',
        );
      }
      payload[key] = encodeValue(value);
    }
    return payload..addAll(_meta.update());
  }

  /// For a soft delete by [actorId].
  Json softDelete({required String actorId}) => actorId.trim().isEmpty
      ? throw const FirestoreError(
          FirestoreErrorCode.invalidArgument,
          message: 'actorId must say who deletes the document.',
        )
      : _meta.softDelete(actorId: actorId);

  /// For undoing a soft delete.
  Json restore() => _meta.restore();

  bool _isMeta(String field) {
    final names = _meta.fields;
    return field == names.createdAt ||
        field == names.updatedAt ||
        _softDelete &&
            (field == names.isDeleted ||
                field == names.deletedAt ||
                field == names.deletedBy);
  }
}

/// Converts what the SDK cannot store or not exactly, also inside lists and
/// maps: a [DateTime] becomes a [Timestamp] and an [Enum] becomes its name.
///
/// The SDK accepts a [DateTime], but keeps only its milliseconds.
Object? encodeValue(Object? value) => switch (value) {
  DateTime() => Timestamp.fromDate(value),
  Enum() => value.name,
  Map<Object?, Object?>() => {
    for (final MapEntry(:key, :value) in value.entries) key: encodeValue(value),
  },
  Iterable<Object?>() => [for (final item in value) encodeValue(item)],
  _ => value,
};
