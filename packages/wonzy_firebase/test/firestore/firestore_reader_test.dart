import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/firestore_guard.dart';
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';

import '../support/firestore_stubs.dart';

String _name(FireDoc doc) => doc.data['name']! as String;

void main() {
  final reader = FirestoreReader(const FirestoreGuard(FireConfig()));
  final oneTry = FirestoreReader(
    const FirestoreGuard(FireConfig(retry: RetryPolicy.none)),
  );

  group('getDocument', () {
    test('turns the document into a model', () async {
      final db = FakeFirebaseFirestore();
      await db.doc('clubs/a').set({'name': 'Chess'});

      final result = await reader.getDocument(
        db.collection('clubs'),
        'a',
        _name,
      );

      expect(result, const FireSuccess<String?, FirestoreError>('Chess'));
    });

    test('a missing document gives null', () async {
      final result = await reader.getDocument(
        FakeFirebaseFirestore().collection('clubs'),
        'a',
        _name,
      );

      expect(result, const FireSuccess<String?, FirestoreError>(null));
    });

    test(
      'a document that is missing in the cache only is unavailable',
      () async {
        final result = await oneTry.getDocument(
          StubCollection(
            StubDocument(
              onGet: (_) async => StubDocumentSnapshot(null, isFromCache: true),
            ),
          ),
          'a',
          _name,
        );

        expect(result.errorOrNull?.code, FirestoreErrorCode.unavailable);
      },
    );

    test('a cached document is a success', () async {
      final result = await oneTry.getDocument(
        StubCollection(
          StubDocument(
            onGet: (_) async =>
                StubSnapshot({'name': 'Chess'}, isFromCache: true),
          ),
        ),
        'a',
        _name,
      );

      expect(result.dataOrNull, 'Chess');
    });

    test('an invalid id fails before any call', () async {
      final reported = <FirestoreError>[];
      final collection = StubCollection(
        StubDocument(onGet: (_) => fail('the SDK must not be called')),
      );

      final result = await FirestoreReader(
        FirestoreGuard(FireConfig(onUnexpectedError: reported.add)),
      ).getDocument(collection, 'a/b', _name);

      expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
      expect(result.errorOrNull?.path, 'clubs');
      expect(collection.ids, isEmpty);
      expect(reported, [same(result.errorOrNull)]);
    });

    test('a parser that throws fails with the path', () async {
      final db = FakeFirebaseFirestore();
      await db.doc('clubs/a').set({'name': 1});
      final reported = <FirestoreError>[];

      final result = await FirestoreReader(
        FirestoreGuard(FireConfig(onUnexpectedError: reported.add)),
      ).getDocument(db.collection('clubs'), 'a', _name);

      final error = result.errorOrNull;
      expect(error?.code, FirestoreErrorCode.parse);
      expect(error?.path, 'clubs/a');
      expect(error?.cause, isA<TypeError>());
      expect('${error?.stackTrace}', contains('_name'));
      expect(reported, [same(error)]);
    });
  });

  group('after the timeout of the server', () {
    FirestoreResult<String?>? read(
      Future<DocumentSnapshot<Json>> Function() cache,
    ) {
      FirestoreResult<String?>? result;
      fakeAsync((async) {
        final document = StubDocument(
          onGet: (options) => options.source == Source.cache
              ? cache()
              : Completer<DocumentSnapshot<Json>>().future,
        );
        unawaited(
          reader
              .getDocument(StubCollection(document), 'a', _name)
              .then((value) => result = value),
        );
        async.elapse(const Duration(seconds: 10));
      });
      return result;
    }

    test('the cached document is used', () {
      final result = read(
        () async => StubSnapshot({'name': 'Chess'}, isFromCache: true),
      );

      expect(result?.dataOrNull, 'Chess');
    });

    test('a document that the cache knows to be missing is null', () {
      final result = read(
        () async => StubDocumentSnapshot(null, isFromCache: true),
      );

      expect(result, const FireSuccess<String?, FirestoreError>(null));
    });

    test('a document that the cache does not know is a timeout', () {
      final result = read(() async => throw sdkError('unavailable'));

      expect(result?.errorOrNull?.code, FirestoreErrorCode.timeout);
    });
  });

  group('getList', () {
    test('keeps the order of the query', () async {
      final db = FakeFirebaseFirestore();
      await db.doc('clubs/a').set({'name': 'Chess'});
      await db.doc('clubs/b').set({'name': 'Art'});

      final result = await reader.getList(
        db.collection('clubs').orderBy('name'),
        _name,
        path: 'clubs',
      );

      expect(result.dataOrNull, ['Art', 'Chess']);
    });

    test('no match is an empty list', () async {
      final result = await reader.getList(
        FakeFirebaseFirestore().collection('clubs'),
        _name,
        path: 'clubs',
      );

      expect(result.dataOrNull, isEmpty);
    });

    test(
      'one document that does not fit fails the list with its path',
      () async {
        final reported = <FirestoreError>[];
        final reader = FirestoreReader(
          FirestoreGuard(FireConfig(onUnexpectedError: reported.add)),
        );

        final result = await reader.getList(
          StubQuery(
            onGet: (_) async => StubQuerySnapshot([
              StubSnapshot({'name': 'Chess'}),
              StubSnapshot({'name': 1}, id: 'b'),
              StubSnapshot({'name': 2}, id: 'c'),
            ]),
          ),
          _name,
          path: 'clubs',
        );

        expect(result.errorOrNull?.code, FirestoreErrorCode.parse);
        expect(result.errorOrNull?.path, 'clubs/b');
        expect(reported, hasLength(1));
      },
    );

    test('an empty answer of the cache is unavailable', () async {
      final result = await oneTry.getList(
        StubQuery(onGet: (_) async => StubQuerySnapshot([], isFromCache: true)),
        _name,
        path: 'clubs',
      );

      expect(result.errorOrNull?.code, FirestoreErrorCode.unavailable);
    });

    for (final (label, cached, expected) in [
      (
        'cached documents are used',
        [
          StubSnapshot({'name': 'Chess'}),
        ],
        const ['Chess'],
      ),
      ('an empty cache is a timeout', const <StubSnapshot>[], null),
    ]) {
      test('after the timeout of the server $label', () {
        fakeAsync((async) {
          FirestoreResult<List<String>>? result;
          unawaited(
            reader
                .getList(
                  StubQuery(
                    onGet: (options) => options.source == Source.cache
                        ? Future.value(
                            StubQuerySnapshot(cached, isFromCache: true),
                          )
                        : Completer<QuerySnapshot<Json>>().future,
                  ),
                  _name,
                  path: 'clubs',
                )
                .then((value) => result = value),
          );

          async.elapse(const Duration(seconds: 10));

          expect(result?.dataOrNull, expected);
          if (expected == null) {
            expect(result?.errorOrNull?.code, FirestoreErrorCode.timeout);
          }
        });
      });
    }
  });

  test('every read asks for estimates of pending server times', () {
    final options = <GetOptions>[];
    fakeAsync((async) {
      Future<T> hang<T>(GetOptions value) {
        options.add(value);
        return Completer<T>().future;
      }

      unawaited(
        reader.getDocument(
          StubCollection(StubDocument(onGet: hang)),
          'a',
          _name,
        ),
      );
      unawaited(reader.getList(StubQuery(onGet: hang), _name, path: 'clubs'));
      async.elapse(const Duration(seconds: 10));
    });

    expect(options.map((option) => option.source), [
      Source.serverAndCache,
      Source.serverAndCache,
      Source.cache,
      Source.cache,
    ]);
    expect(
      options.map((option) => option.serverTimestampBehavior),
      everyElement(ServerTimestampBehavior.estimate),
    );
  });
}
