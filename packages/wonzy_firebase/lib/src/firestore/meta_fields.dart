import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/core/fire_times.dart';

/// The names of the fields that this package writes by itself.
///
/// [FireTimes] says for each collection which of the times are written.
///
/// Rename them to match an existing database:
///
/// ```dart
/// const MetaFields(createdAt: 'created_at', updatedAt: 'updated_at')
/// ```
@immutable
final class MetaFields {
  /// Creates the names. They must be different, and none may be empty or
  /// contain any of `.`, `/`, `~`, `*`, `[`, `]` and a backtick.
  const MetaFields({
    this.createdAt = 'createdAt',
    this.updatedAt = 'updatedAt',
    this.isDeleted = 'isDeleted',
    this.deletedAt = 'deletedAt',
    this.deletedBy = 'deletedBy',
  });

  /// When the document was created, in server time.
  final String createdAt;

  /// When the document was changed last, in server time.
  final String updatedAt;

  /// Whether the document is soft deleted.
  final String isDeleted;

  /// When the document was soft deleted, in server time, or `null`.
  final String deletedAt;

  /// Who soft deleted the document, or `null`.
  final String deletedBy;
}

/// The values that are written to the [MetaFields].
///
/// Every time comes from the server, so Security Rules can compare it with
/// `request.time`.
final class MetaPayloads {
  /// Creates the payloads for [fields], and rejects names that cannot work.
  MetaPayloads(this.fields) {
    final names = [
      fields.createdAt,
      fields.updatedAt,
      fields.isDeleted,
      fields.deletedAt,
      fields.deletedBy,
    ];
    for (final name in names) {
      if (!_fieldName.hasMatch(name) || _reservedName.hasMatch(name)) {
        throw ArgumentError.value(name, 'metaFields', 'not a field name');
      }
    }
    if (names.toSet().length != names.length) {
      throw ArgumentError.value(names, 'metaFields', 'names must be different');
    }
  }

  static final _fieldName = RegExp(r'^[^./~*\[\]`]+$');
  static final _reservedName = RegExp(r'^__.*__$');

  /// The names to use.
  final MetaFields fields;

  /// For a new document.
  Map<String, Object?> create({
    required bool softDelete,
    FireTimes times = FireTimes.both,
  }) => {
    if (times.hasCreated) fields.createdAt: FieldValue.serverTimestamp(),
    ...update(times: times),
    if (softDelete) ...{
      fields.isDeleted: false,
      fields.deletedAt: null,
      fields.deletedBy: null,
    },
  };

  /// For a change of an existing document.
  Map<String, Object?> update({FireTimes times = FireTimes.both}) => {
    if (times.hasUpdated) fields.updatedAt: FieldValue.serverTimestamp(),
  };

  /// For a soft delete by [actorId].
  Map<String, Object?> softDelete({
    required String actorId,
    FireTimes times = FireTimes.both,
  }) => {
    fields.isDeleted: true,
    fields.deletedAt: FieldValue.serverTimestamp(),
    fields.deletedBy: actorId,
    ...update(times: times),
  };

  /// For undoing a soft delete.
  ///
  /// Writes `null` instead of removing the keys, so that Security Rules can
  /// check them.
  Map<String, Object?> restore({FireTimes times = FireTimes.both}) => {
    fields.isDeleted: false,
    fields.deletedAt: null,
    fields.deletedBy: null,
    ...update(times: times),
  };
}
