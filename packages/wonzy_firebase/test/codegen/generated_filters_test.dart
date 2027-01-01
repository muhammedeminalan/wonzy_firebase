// What was written shows in the next read.
// ignore_for_file: unused_result

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

import '../support/firestore_stubs.dart';
import '../support/stub_reference.dart';
import 'models/club.dart';
import 'models/everything.dart';
import 'models/place.dart';

const _fields = ClubFields();
const _home = Address(
  city: 'Izmir',
  place: Place(city: 'x', zone: Zone.south),
  street: 'a',
  sports: [Sport.rowing],
);

void main() {
  group('the path of', () {
    final paths = <FieldRef<Object?>, String>{
      _fields.documentId: 'documentId',
      _fields.name: 'name',
      _fields.memberCount: 'member_count',
      _fields.address: 'address',
      _fields.address.city: 'address.city',
      _fields.address.street: 'address.street name',
      _fields.address.place.zone: 'address.place.zone',
      _fields.address.previous.previous.sports:
          'address.previous.previous.sports',
    };
    for (final MapEntry(key: field, value: path) in paths.entries) {
      test(path, () => expect('$field', path));
    }
  });

  test('a value is compared with what the document stores', () {
    final owner = StubReference();
    final filters = <FireFilter, String>{
      _fields.sport.isEqualTo(Sport.rowing): 'sport isEqualTo rowing',
      _fields.secondSport.isIn([Sport.chess]): 'secondSport isIn [chess]',
      _fields.secondSport.isEqualTo(null): 'secondSport isNull true',
      _fields.days.contains(Sport.chess): 'days contains chess',
      _fields.days.isEqualTo({Sport.chess, null}):
          'days isEqualTo [chess, null]',
      _fields.hours.isEqualTo({'a': Sport.chess}): 'hours isEqualTo {a: chess}',
      _fields.address.place.zone.isNotEqualTo(Zone.north):
          'address.place.zone isNotEqualTo north',
      _fields.address.sports.containsAny([Sport.chess]):
          'address.sports containsAny [chess]',
      _fields.address.place.isEqualTo(const Place(city: 'x')):
          'address.place isEqualTo {city: x, zone: north}',
      _fields.address.isEqualTo(null): 'address isNull true',
      _fields.former.contains(_home):
          'former contains {city: Izmir, place: {city: x, zone: south}, '
          'street name: a, sports: [rowing], previous: null}',
      _fields.owner.isEqualTo(owner): 'owner isEqualTo $owner',
      const EverythingFieldRef(['x']).city.isEqualTo(City.izmir):
          'x.city isEqualTo izmir',
      const EverythingFieldRef(['x']).color.isEqualTo(Color.green):
          'x.color isEqualTo green',
      const EverythingFieldRef<Everything>(['x']).deep.isEqualTo({
        'a': [
          null,
          {
            'b': {null},
          },
        ],
      }): 'x.deep isEqualTo {a: [null, {b: [null]}]}',
      const OdditiesFieldRef(['x']).price.isEqualTo(1):
          r'x.price.in-$ isEqualTo 1',
    };
    for (final MapEntry(key: filter, value: text) in filters.entries) {
      expect('$filter', text);
    }
  });

  group('a query', () {
    late FakeFirebaseFirestore db;
    late ClubCollection clubs;

    setUp(() async {
      db = FakeFirebaseFirestore();
      clubs = WonzyFire(db).clubs;
      await clubs.set(
        'a',
        const Club(
          id: '',
          name: 'Chess',
          memberCount: 5,
          website: 'a.org',
          days: {Sport.chess},
          address: _home,
        ),
      );
      await clubs.set(
        'b',
        const Club(
          id: '',
          name: 'Rowing',
          memberCount: 9,
          website: 'b.org',
          sport: Sport.rowing,
          address: Address(
            city: 'Ankara',
            place: Place(city: 'y'),
          ),
        ),
      );
    });

    final filters = <String, (FireFilter Function(ClubFields c), List<String>)>{
      'a text': ((c) => c.name.isEqualTo('Chess'), ['a']),
      'a number with another name': (
        (c) => c.memberCount.isGreaterThan(5),
        ['b'],
      ),
      'a nested name with a space': (
        (c) => c.address.street.isEqualTo('a'),
        ['a'],
      ),
      'an enum': ((c) => c.sport.isEqualTo(Sport.rowing), ['b']),
      'an enum in a list': ((c) => c.days.contains(Sport.chess), ['a']),
      'a nested field': ((c) => c.address.city.isEqualTo('Izmir'), ['a']),
      'a field in two maps': (
        (c) => c.address.place.zone.isEqualTo(Zone.north),
        ['b'],
      ),
      'the id': ((c) => c.documentId.isEqualTo('b'), ['b']),
    };
    for (final MapEntry(key: label, value: (filter, ids)) in filters.entries) {
      test('finds documents by $label', () async {
        final result = await clubs.where(filter).getList();

        expect(result.dataOrNull?.map((club) => club.id), ids);
      });
    }

    test('sorts by generated fields', () async {
      final result = await clubs
          .orderBy((c) => c.memberCount.descending())
          .getPage(limit: 1);

      expect(result.dataOrNull?.items.single.name, 'Rowing');
    });

    test('gives names with special characters to the SDK as a path', () async {
      // fake_cloud_firestore reads `web.site` as a path of two names.
      final calls = <String>[];
      final recorded = WonzyFire(
        StubFirestore(onCollection: () => RecordingCollection(calls, [])),
      ).clubs;

      await recorded
          .orderBy((c) => c.website.ascending())
          .orderBy((c) => c.address.street.ascending())
          .orderBy((c) => c.address.city.ascending())
          .getList();

      expect(calls, [
        '${FieldPath(const ['web.site'])} up',
        '${FieldPath(const ['address', 'street name'])} up',
        'address.city up',
      ]);
      expect('${FieldPath(const ['web.site'])}', isNot('web.site'));
    });

    test('takes at most 30 values', () async {
      final result = await clubs
          .where((c) => c.memberCount.isIn(List.generate(31, (i) => i)))
          .getList();

      expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
    });
  });
}
