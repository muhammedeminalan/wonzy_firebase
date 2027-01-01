// What was written shows in the next read.
// ignore_for_file: unused_result

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart'
    show AggregateQuerySnapshot;
import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

import '../support/firestore_stubs.dart';

void main() {
  group('with documents', () {
    late SoftDeleteCollectionRef<String> things;

    setUp(() async {
      final db = FakeFirebaseFirestore();
      things = SoftDeleteCollectionRef<String>(
        WonzyFire(db),
        path: 'things',
        fromDoc: (doc) => throw StateError('An aggregate reads no model.'),
        toMap: (_) => {},
      );
      for (final (i, size) in [1, 2, 6, 100].indexed) {
        await db.doc('things/$i').set({
          'size': size,
          'box': {'side-length': size + 0.5},
          'isDeleted': size == 100,
        });
      }
    });

    test('count knows the filters, the limit and the soft delete', () async {
      expect((await things.count()).dataOrNull, 3);
      expect((await things.includeDeleted().count()).dataOrNull, 4);
      expect((await things.limit(2).count()).dataOrNull, 2);
      expect(
        (await things.where((f) => f['size'].isGreaterThan(1)).count())
            .dataOrNull,
        2,
      );
    });

    test('sum adds up the field', () async {
      final sum = await things.sum((f) => f['size'].asNumber);

      expect(sum.dataOrNull, 9.0);
    });

    test('average is the mean of the field', () async {
      final average = await things.average((f) => f['size'].asNumber);

      expect(average.dataOrNull, 3.0);
    });

    test('a field in a map can have any simple name', () async {
      final sum = await things.sum((f) => f['box.side-length'].asNumber);

      expect(sum.dataOrNull, 10.5);
    });

    test('nothing to add up is 0, and has no mean', () async {
      final none = things.where((f) => f['size'].isGreaterThan(500));

      expect((await none.count()).dataOrNull, 0);
      expect((await none.sum((f) => f['size'].asNumber)).dataOrNull, 0.0);
      final average = await none.average((f) => f['size'].asNumber);
      expect(average, const FireSuccess<double?, FirestoreError>(null));
    });
  });

  group('of the SDK', () {
    late List<String> calls;
    late Future<AggregateQuerySnapshot> Function() onAggregate;
    late CollectionRef<String> things;

    setUp(() {
      calls = [];
      final native = RecordingCollection(
        calls,
        [],
        onAggregate: () => onAggregate(),
      );
      things = CollectionRef<String>(
        WonzyFire(
          StubFirestore(onCollection: () => native),
          config: const FireConfig(retry: RetryPolicy.none),
        ),
        path: 'things',
        fromDoc: (doc) => doc.id,
        toMap: (_) => {},
      );
    });

    test('gets the path of the field', () async {
      onAggregate = () async => StubAggregate(value: 2);

      await things.sum((f) => const FieldRef<int>(['a', 'b-c']));
      await things.average((f) => const FieldRef<double?>(['d']));

      expect(calls, ['sum a.b-c', 'average d']);
    });

    final paths = [
      ['a.b'],
      [''],
      <String>[],
      ['a', 'b*'],
    ];
    for (final path in paths) {
      test('is not asked for the path $path', () async {
        onAggregate = () => throw StateError('asked');

        final result = await things.sum((f) => FieldRef<int>(path));

        expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
      });
    }

    test('without an answer fails: the cache does not count', () {
      onAggregate = () => Completer<Never>().future;

      fakeAsync((async) {
        List<FirestoreResult<Object?>>? results;
        unawaited(
          Future.wait<FirestoreResult<Object?>>([
            things.count(),
            things.sum((f) => f['size'].asNumber),
            things.average((f) => f['size'].asNumber),
          ]).then((value) => results = value),
        );
        async.elapse(const FireConfig().readTimeout);

        expect(
          results?.map((result) => result.errorOrNull?.code),
          List.filled(3, FirestoreErrorCode.timeout),
        );
      });
    });

    test('offline fails', () async {
      onAggregate = () => throw sdkError('unavailable');

      final result = await things.count();

      expect(result.errorOrNull?.code, FirestoreErrorCode.unavailable);
    });
  });
}
