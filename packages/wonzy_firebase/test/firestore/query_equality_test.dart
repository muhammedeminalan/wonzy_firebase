import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

typedef _Query = FireQuery<String, DocFields>;

void main() {
  final fire = WonzyFire(FakeFirebaseFirestore());

  SoftDeleteCollectionRef<String> clubs({
    WonzyFire? of,
    String path = 'clubs',
  }) => SoftDeleteCollectionRef(
    of ?? fire,
    path: path,
    fromDoc: (doc) => doc.id,
    toMap: (_) => {},
  );

  final same = <String, _Query Function()>{
    'a collection': clubs,
    'every document': () => clubs().includeDeleted(),
    'the deleted documents': () => clubs().onlyDeleted(),
    'a condition': () => clubs().where((f) => f['a'].isEqualTo(1)),
    'a list of values': () => clubs().where((f) => f['a'].isIn([1, 2])),
    'a time': () => clubs().where((f) => f['a'].isLessThan(DateTime(2027))),
    'a map': () => clubs().where(
      (f) => f['a'].isEqualTo({
        'b': [1],
      }),
    ),
    'a composite': () =>
        clubs().where((f) => f['a'].isEqualTo(1) | f['b'].isEqualTo(2)),
    'the other composite': () =>
        clubs().where((f) => f['a'].isEqualTo(1) & f['b'].isEqualTo(2)),
    'an order': () => clubs().orderBy((f) => f['a'].ascending()),
    'the other direction': () => clubs().orderBy((f) => f['a'].descending()),
    'a bound': () => clubs().orderBy((f) => f['a'].ascending(startAt: 1)),
    'another bound': () => clubs().orderBy((f) => f['a'].ascending(endAt: 1)),
    'a limit': () => clubs().limit(1),
    'the last ones': () => clubs().limitToLast(1),
    'another limit': () => clubs().limit(2),
    'another value': () => clubs().where((f) => f['a'].isEqualTo(2)),
    'another operator': () => clubs().where((f) => f['a'].isNotEqualTo(1)),
    'another field': () => clubs().where((f) => f['b'].isEqualTo(1)),
    'the id': () => clubs().where((f) => f.documentId.isEqualTo('1')),
    'another path': () => clubs(path: 'schools'),
    'another WonzyFire': () =>
        clubs(of: WonzyFire(FakeFirebaseFirestore())).limit(3),
  };

  for (final MapEntry(key: name, value: query) in same.entries) {
    if (name != 'another WonzyFire') {
      test('$name is equal to itself', () {
        expect(query(), query());
        expect(query().hashCode, query().hashCode);
      });
    }

    test('$name differs from everything else', () {
      for (final MapEntry(key: other, value: otherQuery) in same.entries) {
        if (other != name) {
          expect(query(), isNot(otherQuery()), reason: other);
        }
      }
    });
  }

  test('equal numbers of another type are equal, and so is the hash', () {
    final whole = clubs().where((f) => f['a'].isEqualTo(1));
    final real = clubs().where((f) => f['a'].isEqualTo(1.0));

    expect(whole, real);
    expect(whole.hashCode, real.hashCode);
  });

  test('other WonzyFires have other queries', () {
    expect(clubs(), isNot(clubs(of: WonzyFire(FakeFirebaseFirestore()))));
  });

  test('another model is another query', () {
    final anything = SoftDeleteCollectionRef<Object>(
      fire,
      path: 'clubs',
      fromDoc: (doc) => doc.id,
      toMap: (_) => {},
    );

    expect(anything, isNot(clubs()));
    expect(clubs(), isNot(anything));
  });
}
