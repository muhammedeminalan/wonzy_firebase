import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/meta_fields.dart'
    show MetaPayloads;
import 'package:wonzy_firebase/src/firestore/write_payloads.dart';

Matcher _invalid(String message) => throwsA(
  isA<FirestoreError>()
      .having((e) => e.code, 'code', FirestoreErrorCode.invalidArgument)
      .having((e) => e.message, 'message', contains(message)),
);

void main() {
  final serverTime = FieldValue.serverTimestamp();
  final softDelete = WritePayloads(
    MetaPayloads(const MetaFields()),
    softDelete: true,
  );
  final plain = WritePayloads(
    MetaPayloads(const MetaFields()),
    softDelete: false,
  );
  final renamed = WritePayloads(
    MetaPayloads(const MetaFields(createdAt: 'created_at')),
    softDelete: false,
  );

  group('create', () {
    test('adds the meta fields', () {
      expect(softDelete.create({'name': 'Chess'}), {
        'name': 'Chess',
        'createdAt': serverTime,
        'updatedAt': serverTime,
        'isDeleted': false,
        'deletedAt': null,
        'deletedBy': null,
      });
    });

    test('ignores meta fields of a model that was read before', () {
      final time = DateTime.utc(2020);

      expect(
        softDelete.create({
          'createdAt': time,
          'updatedAt': time,
          'isDeleted': true,
          'deletedAt': time,
          'deletedBy': 'u1',
        }),
        softDelete.create({}),
      );
    });

    test('keeps fields that are meta fields only with soft delete', () {
      final payload = plain.create({
        'isDeleted': true,
        'deletedAt': 1,
        'deletedBy': 'u1',
      });

      expect(payload, {
        'isDeleted': true,
        'deletedAt': 1,
        'deletedBy': 'u1',
        'createdAt': serverTime,
        'updatedAt': serverTime,
      });
    });

    test('with a renamed field the default name is free', () {
      expect(renamed.create({'createdAt': 1, 'created_at': 2}), {
        'createdAt': 1,
        'created_at': serverTime,
        'updatedAt': serverTime,
      });
    });
  });

  group('update', () {
    test('adds the time of the change', () {
      expect(softDelete.update({'name': 'Chess', 'address.city': 'Ankara'}), {
        'name': 'Chess',
        'address.city': 'Ankara',
        'updatedAt': serverTime,
      });
    });

    test('without a change is invalid', () {
      expect(() => softDelete.update({}), _invalid('no field'));
    });

    for (final key in <Object>[
      'createdAt',
      'updatedAt',
      'isDeleted',
      'deletedAt',
      'deletedBy',
      'deletedBy.name',
      FieldPath(const ['isDeleted']),
    ]) {
      test('of the meta field $key is invalid', () {
        expect(() => softDelete.update({key: 1}), _invalid('automatically'));
      });
    }

    test('of a field inside a map with the name of a meta field is fine', () {
      expect(softDelete.update({'parent.createdAt': 1}), {
        'parent.createdAt': 1,
        'updatedAt': serverTime,
      });
    });

    test('without soft delete only the times are reserved', () {
      expect(plain.update({'isDeleted': 1}), {
        'isDeleted': 1,
        'updatedAt': serverTime,
      });
      expect(() => plain.update({'createdAt': 1}), _invalid('createdAt'));
    });
  });

  test('an enum is stored by its name', () {
    expect(
      plain.update({
        'kind': WriteStatus.queued,
        'kinds': [WriteStatus.confirmed],
      }),
      {
        'kind': 'queued',
        'kinds': ['confirmed'],
        'updatedAt': serverTime,
      },
    );
  });

  test('times keep their microseconds, also inside lists and maps', () {
    final time = DateTime.utc(2027, 1, 1, 0, 0, 0, 1, 2);
    final stored = Timestamp.fromDate(time);
    final fields = {
      'at': time,
      'list': [time],
      'set': {time},
      'map': {
        'deep': [
          {'at': time.toLocal()},
        ],
      },
    };
    final expected = {
      'at': stored,
      'list': [stored],
      'set': [stored],
      'map': {
        'deep': [
          {'at': stored},
        ],
      },
    };

    expect(plain.create(fields), containsPair('at', stored));
    expect({
      for (final key in fields.keys) key: plain.create(fields)[key],
    }, expected);
    expect({
      for (final key in fields.keys) key: plain.update(fields)[key],
    }, expected);
  });
}
