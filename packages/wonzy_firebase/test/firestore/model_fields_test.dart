import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

enum _Day { monday, sunday }

final class _ThingFields extends TypedFields {
  const _ThingFields();

  ListFieldRef<String, List<String>> get tags => ListFieldRef(const ['tags']);
  ListFieldRef<_Day, Set<_Day>> get days =>
      ListFieldRef(const ['days'], encodeItem: (day) => day.name);
  FieldRef<int> get size => const FieldRef(['size']);
  FieldRef<double?> get share => const FieldRef(['share']);
  FieldRef<DateTime?> get openedAt => const FieldRef(['openedAt']);
  _AddressFieldRef get address => const _AddressFieldRef(['address']);
}

final class _AddressFieldRef extends MapFieldRef<Map<String, Object?>> {
  const _AddressFieldRef(super.segments);

  FieldRef<String> get city => FieldRef(pathOf('city'));
  FieldRef<String> get street => FieldRef(pathOf('street.name'));
  _AddressFieldRef get previous => _AddressFieldRef(pathOf('previous'));
}

void main() {
  late FakeFirebaseFirestore db;
  late TypedCollection<String, _ThingFields> things;

  setUp(() async {
    db = FakeFirebaseFirestore();
    things = TypedCollection(
      WonzyFire(db),
      path: 'things',
      fields: const _ThingFields(),
      fromDoc: (doc) => doc.id,
      toMap: (_) => {},
    );
    await db.doc('things/a').set({
      'tags': ['x', 'y'],
      'days': ['monday'],
      'address': {
        'city': 'Izmir',
        'previous': {'city': 'Ankara'},
      },
    });
    await db.doc('things/b').set({
      'tags': ['y'],
      'days': ['monday', 'sunday'],
      'address': {'city': 'Ankara'},
    });
  });

  final filters =
      <String, (FireFilter Function(_ThingFields fields), List<String>)>{
        'an item': ((f) => f.tags.contains('x'), ['a']),
        'one of several items': (
          (f) => f.tags.containsAny(['x', 'y']),
          ['a', 'b'],
        ),
        'an item that is converted': (
          (f) => f.days.contains(_Day.sunday),
          ['b'],
        ),
        'several that are converted': (
          (f) => f.days.containsAny({_Day.monday}),
          ['a', 'b'],
        ),
        'a field in a map': ((f) => f.address.city.isEqualTo('Ankara'), ['b']),
        'a field in a map in a map': (
          (f) => f.address.previous.city.isEqualTo('Ankara'),
          ['a'],
        ),
      };
  for (final MapEntry(key: label, value: (filter, ids)) in filters.entries) {
    test('filters by $label', () async {
      expect((await things.where(filter).getList()).dataOrNull, ids);
    });
  }

  test('changes what the type of the field allows', () async {
    await db.doc('things/c').set({
      'size': 1,
      'days': ['monday'],
      'tags': ['x', 'y', 'x'],
      'address': {'city': 'Izmir', 'zip': 1},
    });

    final result = await things.update(
      'c',
      (f) => [
        f.size.increment(2),
        f.share.increment(0.5),
        f.openedAt.serverTimestamp(),
        f.days.arrayUnion([_Day.sunday, _Day.monday]),
        f.tags.arrayRemove({'x'}),
        f.address.city.set('Ankara'),
      ],
    );

    expect(result.isSuccess, isTrue);
    final data = (await db.doc('things/c').get()).data()!;
    expect(data, {
      'size': 3,
      'share': 0.5,
      'openedAt': isNotNull,
      'days': ['monday', 'sunday'],
      'tags': ['y'],
      'address': {'city': 'Ankara', 'zip': 1},
      'updatedAt': isNotNull,
    });
  });

  test('replaces a list with converted items, or removes it', () async {
    await things.update(
      'b',
      (f) => [
        f.days.set({_Day.sunday}),
        f.tags.delete(),
      ],
    );

    final data = (await db.doc('things/b').get()).data()!;
    expect(data['days'], ['sunday']);
    expect(data, isNot(contains('tags')));
  });

  test('an item null stays null in a whole list', () {
    final numbers = ListFieldRef<int?, List<int?>>(const [
      'numbers',
    ], encodeItem: (item) => -item!);

    expect('${numbers.isEqualTo([1, null])}', 'numbers isEqualTo [-1, null]');
  });

  test('a whole list is converted too', () {
    // fake_cloud_firestore cannot compare lists.
    expect(
      '${const _ThingFields().days.isEqualTo({_Day.sunday})}',
      'days isEqualTo [sunday]',
    );
    expect(
      '${const _ThingFields().tags.isEqualTo(['y'])}',
      'tags isEqualTo [y]',
    );
  });

  test('a set of plain values is sent as a list', () {
    final numbers = ListFieldRef<int, Set<int>>(const ['numbers']);

    expect('${numbers.set({1, 2})}', 'numbers: [1, 2]');
    expect('${numbers.isEqualTo({1, 2})}', 'numbers isEqualTo [1, 2]');
  });

  test('a nullable list has no item null', () async {
    final field = ListFieldRef<int?, List<int?>?>(const [
      'tags',
    ], encodeItem: (item) => -item!);

    final result = await things.where((_) => field.contains(null)).getList();

    expect(result.errorOrNull?.code, FirestoreErrorCode.invalidArgument);
  });
}
