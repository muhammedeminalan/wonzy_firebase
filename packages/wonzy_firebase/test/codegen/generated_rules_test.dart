// What was written shows in the next read.
// ignore_for_file: unused_result

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import 'models/review.dart';
import 'models/reviewer.dart';

const _ada = Reviewer(name: 'Ada');
const _secret = Reviewer(name: 'secret');

Review _review({
  String title = 'Good',
  Reviewer author = _ada,
  int stars = 1,
  double? price,
  List<String> tags = const [],
  Set<Topic>? topics,
  List<Reviewer> readers = const [],
  Map<String, List<Panel?>> panels = const {},
}) => Review(
  id: 'a',
  title: title,
  author: author,
  stars: stars,
  price: price,
  tags: tags,
  topics: topics,
  readers: readers,
  panels: panels,
);

void main() {
  late FakeFirebaseFirestore db;
  late WonzyFire fire;
  late ReviewCollection reviews;
  late List<FirestoreError> reported;

  setUp(() {
    db = FakeFirebaseFirestore();
    reported = [];
    fire = WonzyFire(db, config: FireConfig(onUnexpectedError: reported.add));
    reviews = fire.reviews;
  });

  Future<Map<String, Object?>?> stored(String id) async =>
      (await db.doc('reviews/$id').get()).data();

  void expectInvalid(FirestoreResult<Object?> result, String message) {
    final error = result.errorOrNull;
    expect(error?.code, FirestoreErrorCode.invalidArgument);
    expect(error?.message, message);
    expect('$error', isNot(contains('secret')));
    expect(reported, [error]);
  }

  final broken = {
    _review(title: ''): 'The field "Review.title" must not be empty.',
    _review(title: 'secret text'):
        'The field "Review.title" must have a length of at most 10.',
    _review(stars: 0): 'The field "Review.stars" must be at least 1.',
    _review(stars: 6): 'The field "Review.stars" must be at most 5.',
    _review(price: 9.51): 'The field "Review.the price" must be at most 9.5.',
    _review(tags: ['a', 'b', 'c']):
        'The field "Review.tags" must have a length of at most 2.',
    _review(topics: {}): 'The field "Review.topics" must not be empty.',
    _review(author: _secret):
        'The field "Review.author.name" must have a length of at most 5.',
    _review(
      author: const Reviewer(name: 'Ada', friend: _secret),
    ): 'The field "Review.author.friend.name" must have a length of at most '
        '5.',
    _review(
      readers: [
        _ada,
        const Reviewer(name: 'Ada', age: 17),
      ],
    ): 'The field "Review.readers[1].age" must be at least 18.',
    _review(
      panels: {
        'secret': [null, const Panel(chair: _secret)],
      },
    ): 'The field "Review.panels[*][1].chair.name" must have a length of at '
        'most 5.',
  };
  for (final MapEntry(key: review, value: message) in broken.entries) {
    test('a document is not written: $message', () async {
      expectInvalid(await reviews.add(review), message);

      expect((await db.collection('reviews').get()).docs, isEmpty);
    });
  }

  test('a document at the limits is written and read', () async {
    final result = await reviews.set(
      'a',
      _review(
        title: '1234567890',
        author: const Reviewer(name: '12345', age: 18, friend: _ada),
        stars: 5,
        price: 9.5,
        tags: ['', ''],
        topics: {Topic.food},
        readers: [_ada, _ada, _ada],
        panels: {'': []},
      ),
    );

    expect(result.isSuccess, isTrue);
    expect((await reviews.get('a')).dataOrNull?.author.age, 18);
  });

  group('nothing of', () {
    const message = 'The field "Review.stars" must be at least 1.';
    final wrong = _review(stars: 0);

    test('a replaced document changes', () async {
      await reviews.set('a', _review());

      expectInvalid(await reviews.set('a', wrong), message);

      expect((await stored('a'))?['stars'], 1);
    });

    test('a batch is written', () async {
      expectInvalid(
        await fire.runBatch((batch) {
          reviews.inBatch(batch)
            ..set('a', _review())
            ..set('b', wrong);
        }),
        message,
      );

      expect(await stored('a'), isNull);
    });

    // The fake SDK writes before the end of a transaction, so this has one
    // write only.
    test('a transaction is written', () async {
      expectInvalid(
        await fire.runTransaction<void>((transaction) async {
          reviews.inTransaction(transaction).set('a', wrong);
        }),
        message,
      );

      expect(await stored('a'), isNull);
    });
  });

  group('a change', () {
    final wrong = <String, List<FieldChange> Function(ReviewFields c)>{
      'The field "title" must not be empty.': (c) => [
        c.stars.set(2),
        c.title.set(''),
      ],
      'The field "the price" must be at most 9.5.': (c) => [c.price.set(10)],
      'The field "topics" must not be empty.': (c) => [c.topics.set({})],
      'The field "author.name" must have a length of at most 5.': (c) => [
        c.author.set(_secret),
      ],
      'The field "author.friend.age" must be at least 18.': (c) => [
        c.author.friend.age.set(17),
      ],
      'The field "readers[0].name" must have a length of at most 5.': (c) => [
        c.readers.arrayUnion([_secret]),
      ],
      'The field "panels[*][0].chair.name" must have a length of at most 5.':
          (c) => [
            c.panels.set({
              'secret': [const Panel(chair: _secret)],
            }),
          ],
    };
    for (final MapEntry(key: message, value: changes) in wrong.entries) {
      test('is not written: $message', () async {
        await reviews.set('a', _review());
        final before = await stored('a');

        expectInvalid(await reviews.update('a', changes), message);

        expect(await stored('a'), before);
      });
    }

    test('whose result is not known is written', () async {
      await reviews.set('a', _review(tags: ['a', 'b']));

      final result = await reviews.update(
        'a',
        (c) => [
          c.stars.increment(10),
          c.tags.arrayUnion(['c']),
        ],
      );

      expect(result.isSuccess, isTrue);
      expect(await stored('a'), containsPair('stars', 11));
      expect(await stored('a'), containsPair('tags', ['a', 'b', 'c']));
    });
  });

  group('a document that is older than a rule', () {
    setUp(
      () => db.doc('reviews/old').set({
        'title': '',
        'author': {'name': 'A long name'},
        'stars': 9,
      }),
    );

    test('can be read and found', () async {
      final review = (await reviews.get('old')).dataOrNull;
      expect((review?.title, review?.stars), ('', 9));
      expect(review?.author.name, 'A long name');

      final found = await reviews
          .where((c) => c.stars.isGreaterThan(5))
          .getList();
      expect(found.dataOrNull, hasLength(1));
    });

    test('can be changed, but not written as a whole', () async {
      final changed = await reviews.update('old', (c) => [c.note.set('x')]);
      expect(changed.isSuccess, isTrue);

      final review = (await reviews.get('old')).dataOrNull;
      expectInvalid(
        await reviews.set('old', review!),
        'The field "Review.title" must not be empty.',
      );
    });
  });

  test('a change of every document is not written', () async {
    await db.doc('reviews/a').set({'stars': 3});

    final result = await reviews
        .where((r) => r.stars.isEqualTo(3))
        .updateAll((r) => [r.stars.set(9)]);

    expectInvalid(result, 'The field "stars" must be at most 5.');
    expect(await stored('a'), {'stars': 3});
  });
}
