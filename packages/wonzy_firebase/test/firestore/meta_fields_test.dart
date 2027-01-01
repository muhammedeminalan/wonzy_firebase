import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/firestore/meta_fields.dart';

void main() {
  final serverTime = FieldValue.serverTimestamp();
  const renamed = MetaFields(
    createdAt: 'created_at',
    updatedAt: 'updated_at',
    isDeleted: 'deleted',
    deletedAt: 'deleted_at',
    deletedBy: 'deleted_by',
  );

  for (final (label, fields) in [
    ('default', const MetaFields()),
    ('renamed', renamed),
  ]) {
    group('with $label names', () {
      final payloads = MetaPayloads(fields);

      test('create writes both times and a live document', () {
        expect(payloads.create(softDelete: true), {
          fields.createdAt: serverTime,
          fields.updatedAt: serverTime,
          fields.isDeleted: false,
          fields.deletedAt: null,
          fields.deletedBy: null,
        });
      });

      test('create without soft delete writes the times only', () {
        expect(payloads.create(softDelete: false), {
          fields.createdAt: serverTime,
          fields.updatedAt: serverTime,
        });
      });

      test('update writes the time of the change only', () {
        expect(payloads.update(), {fields.updatedAt: serverTime});
      });

      for (final actorId in ['u1', 'u2']) {
        test('softDelete writes that $actorId did it, and when', () {
          expect(payloads.softDelete(actorId: actorId), {
            fields.isDeleted: true,
            fields.deletedAt: serverTime,
            fields.deletedBy: actorId,
            fields.updatedAt: serverTime,
          });
        });
      }

      test('restore writes null and keeps the keys', () {
        final payload = payloads.restore();

        expect(payload, {
          fields.isDeleted: false,
          fields.deletedAt: null,
          fields.deletedBy: null,
          fields.updatedAt: serverTime,
        });
        expect(payload, contains(fields.deletedAt));
        expect(payload, contains(fields.deletedBy));
      });
    });
  }

  test('the renamed names are all different from the defaults', () {
    const defaults = MetaFields();

    expect(
      MetaPayloads(renamed)
          .create(softDelete: true)
          .keys
          .toSet()
          .intersection(
            MetaPayloads(defaults).create(softDelete: true).keys.toSet(),
          ),
      isEmpty,
    );
  });

  for (final name in [
    '',
    'a.b',
    'a/b',
    'a~',
    'a*',
    '[a',
    'a]',
    '`a',
    '__a__',
  ]) {
    test('the name "$name" is rejected', () {
      expect(
        () => MetaPayloads(MetaFields(createdAt: name)),
        throwsArgumentError,
      );
      expect(
        () => MetaPayloads(MetaFields(updatedAt: name)),
        throwsArgumentError,
      );
      expect(
        () => MetaPayloads(MetaFields(isDeleted: name)),
        throwsArgumentError,
      );
      expect(
        () => MetaPayloads(MetaFields(deletedAt: name)),
        throwsArgumentError,
      );
      expect(
        () => MetaPayloads(MetaFields(deletedBy: name)),
        throwsArgumentError,
      );
    });
  }

  test('the same name twice is rejected', () {
    expect(
      () => MetaPayloads(const MetaFields(updatedAt: 'createdAt')),
      throwsArgumentError,
    );
    expect(
      () => MetaPayloads(const MetaFields(deletedAt: 'x', deletedBy: 'x')),
      throwsArgumentError,
    );
  });
}
