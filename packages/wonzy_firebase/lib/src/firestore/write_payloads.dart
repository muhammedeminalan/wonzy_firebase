import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/core/fire_times.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/meta_fields.dart';

/// Builds what a write sends: the fields of the caller and the meta fields.
///
/// Throws a [FirestoreError] for input that cannot be right. Call it inside a
/// guarded call, which turns that into a failure before anything is sent.
final class WritePayloads {
  /// Creates the payloads of one collection.
  const WritePayloads(
    this._meta, {
    required bool softDelete,
    FireTimes times = FireTimes.both,
  }) : _softDelete = softDelete,
       _times = times;

  final MetaPayloads _meta;
  final bool _softDelete;
  final FireTimes _times;

  /// For a document that is written as a whole.
  ///
  /// Meta fields in [fields] are ignored: a model that was read before has
  /// them, and only this package writes them.
  Json create(Json fields) => {
    for (final MapEntry(:key, :value) in fields.entries)
      if (!_isMeta(key)) key: value,
    ..._meta.create(softDelete: _softDelete, times: _times),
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
    return {..._checked(changes), ..._meta.update(times: _times)};
  }

  /// For a soft delete by [actorId], with [changes] as for [update].
  Map<Object, Object?> softDelete({
    required String actorId,
    Map<Object, Object?> changes = const {},
  }) => actorId.trim().isEmpty
      ? throw const FirestoreError(
          FirestoreErrorCode.invalidArgument,
          message: 'actorId must say who deletes the document.',
        )
      : {
          ..._checked(changes),
          ..._meta.softDelete(actorId: actorId, times: _times),
        };

  /// For undoing a soft delete, with [changes] as for [update].
  Map<Object, Object?> restore([Map<Object, Object?> changes = const {}]) => {
    ..._checked(changes),
    ..._meta.restore(times: _times),
  };

  Map<Object, Object?> _checked(Map<Object, Object?> changes) {
    for (final key in changes.keys) {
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
    }
    return changes;
  }

  bool _isMeta(String field) {
    final names = _meta.fields;
    return _times.hasCreated && field == names.createdAt ||
        _times.hasUpdated && field == names.updatedAt ||
        _softDelete &&
            (field == names.isDeleted ||
                field == names.deletedAt ||
                field == names.deletedBy);
  }
}
