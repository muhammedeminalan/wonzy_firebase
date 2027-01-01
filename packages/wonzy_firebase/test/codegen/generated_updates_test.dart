// What was written shows in the next read.
// ignore_for_file: unused_result

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

import 'models/club.dart';
import 'models/place.dart';

const _home = Address(
  city: 'Izmir',
  place: Place(city: 'x', zone: Zone.south),
  sports: [Sport.rowing],
);

const Map<String, Object?> _storedHome = {
  'city': 'Izmir',
  'place': {'city': 'x', 'zone': 'south'},
  'street name': null,
  'sports': ['rowing'],
  'previous': null,
};

void main() {
  late FakeFirebaseFirestore db;
  late ClubCollection clubs;

  setUp(() async {
    db = FakeFirebaseFirestore();
    clubs = WonzyFire(db).clubs;
    await clubs.set(
      'a',
      const Club(
        id: 'a',
        name: 'Chess',
        memberCount: 5,
        address: _home,
        tags: ['a', 'b'],
        days: {Sport.chess},
      ),
    );
    await db.doc('clubs/a').update({'updatedAt': null});
  });

  Future<Map<String, Object?>> stored() async =>
      (await db.doc('clubs/a').get()).data()!;

  test('a change of every kind is stored like the whole model', () async {
    final before = await stored();

    final result = await clubs.update(
      'a',
      (c) => [
        c.name.set('Rowing'),
        c.memberCount.increment(2),
        c.rating.increment(0.5),
        c.sport.set(Sport.rowing),
        c.secondSport.set(Sport.chess),
        c.openedAt.serverTimestamp(),
        c.tags.arrayUnion(['b', 'c']),
        c.days.arrayRemove([Sport.chess]),
        c.former.arrayUnion([_home]),
        c.hours.set({'mon': Sport.chess}),
        c.address.city.set('Ankara'),
        c.address.place.zone.set(Zone.north),
        c.address.sports.arrayUnion([Sport.chess]),
        c.address.previous.set(_home),
        c.owner.delete(),
      ],
    );

    expect(result.isSuccess, isTrue);
    expect(
      await stored(),
      {
        ...before,
        'name': 'Rowing',
        'member_count': 7,
        'rating': 0.5,
        'sport': 'rowing',
        'secondSport': 'chess',
        'openedAt': isA<Timestamp>(),
        'tags': ['a', 'b', 'c'],
        'days': <Object?>[],
        'former': [_storedHome],
        'hours': {'mon': 'chess'},
        'address': {
          ..._storedHome,
          'city': 'Ankara',
          'place': {'city': 'x', 'zone': 'north'},
          'sports': ['rowing', 'chess'],
          'previous': _storedHome,
        },
        'updatedAt': isA<Timestamp>(),
      }..remove('owner'),
    );
  });

  test('the model reads what the changes have written', () async {
    await clubs.update(
      'a',
      (c) => [
        c.former.set([_home, _home]),
        c.days.set({Sport.rowing, null}),
        c.address.set(null),
      ],
    );

    final club = (await clubs.get('a')).dataOrNull!;
    expect(club.former.map((address) => address.place.zone), [
      Zone.south,
      Zone.south,
    ]);
    expect(club.days, {Sport.rowing, null});
    expect(club.address, isNull);
    expect(club.updatedAt, isNotNull);
  });

  // What the documentation of `MapFieldRef` warns about.
  test(
    'a change in a map that is null can lack what the model needs',
    () async {
      await clubs.update('a', (c) => [c.address.set(null)]);

      await clubs.update('a', (c) => [c.address.city.set('Ankara')]);

      expect((await stored())['address'], {'city': 'Ankara'});
      final error = (await clubs.get('a')).errorOrNull;
      expect(error?.code, FirestoreErrorCode.parse);
      expect(error?.message, contains('Club.address.place'));
    },
  );

  final wrong = <String, List<FieldChange> Function(ClubFields c)>{
    'the same field twice': (c) => [c.name.set('a'), c.name.set('b')],
    'a map and a field in it': (c) => [
      c.address.set(_home),
      c.address.city.set('Ankara'),
    ],
    'a field that is written automatically': (c) => [
      c.updatedAt.serverTimestamp(),
    ],
    'the id': (c) => [c.documentId.set('b')],
  };
  for (final MapEntry(key: label, value: changes) in wrong.entries) {
    test('a change of $label fails and writes nothing', () async {
      final before = await stored();

      final result = await clubs.update('a', changes);

      expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
      expect(await stored(), before);
    });
  }
}
