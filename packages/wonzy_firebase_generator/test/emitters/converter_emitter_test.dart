import 'package:test/test.dart';

import '../support/generated.dart';
import '../support/sources.dart';

const _name = 'final String name;';

void main() {
  test('the converters of a collection', () async {
    final output = await generateClub('''
@FireCollection('clubs', softDelete: true)
class Club {
  const Club({required this.id, required this.name, required this.memberCount});

  @FireId()
  final String id;
  final String name;
  final int memberCount;
}
''');

    expect(
      output,
      startsWith(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'club.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
Club _$ClubFromDoc(FireDoc $doc) {
  final $fields = FireMapReader('Club', $doc.data);
  return Club(
    id: $doc.id,
    name: $fields['name'].asString(),
    memberCount: $fields['memberCount'].asInt(),
  );
}

Map<String, Object?> _$ClubToMap(Club $model) => {
  'name': $model.name,
  'memberCount': $model.memberCount,
};
'''),
    );
  });

  test('a document that is only an id', () async {
    final output = await generateClub('''
@FireCollection('followers')
class Follower { const Follower(this.id); final String id; }
''');

    expect(
      output,
      contains(r'''
@wonzyCodegenV1
Follower _$FollowerFromDoc(FireDoc $doc) {
  return Follower($doc.id);
}

Map<String, Object?> _$FollowerToMap(Follower $model) => {};
'''),
    );
  });

  test('the converters of a nested model', () async {
    final output = await generateClub('''
@FireModel()
class Address {
  const Address(this.city, {this.zip = 0});
  final String city;
  final int? zip;
}
''');

    expect(
      output,
      contains(r'''
@wonzyCodegenV1
Address _$AddressFromMap(Map<String, Object?> $map, [FireValueReader? $place]) {
  final $fields = FireMapReader('Address', $map, $place);
  return Address(
    $fields['city'].asString(),
    zip: $fields['zip'].orDefault(
      0,
      ($value) => $value.orNull(($value) => $value.asInt()),
    ),
  );
}

Map<String, Object?> _$AddressToMap(Address $model) => {
  'city': $model.city,
  'zip': $model.zip,
};

/// Stores the model inside of a document.
extension AddressFireModel on Address {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Address fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$AddressFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$AddressToMap(this);
}
'''),
    );
  });

  group('a library', () {
    const ignore =
        '// ignore_for_file: deprecated_member_use_from_same_package\n';

    const deprecated = {
      'model': '@deprecated class Club { const Club(this.name); $_name }',
      'constructor': 'class Club { @deprecated const Club(this.name); $_name }',
      'parameter': 'class Club { const Club(@deprecated this.name); $_name }',
      'field': 'class Club { const Club(this.name); @deprecated $_name }',
    };
    for (final MapEntry(key: what, value: code) in deprecated.entries) {
      test('with a deprecated $what may use it', () async {
        final output = await generateClub('@FireModel()\n$code');

        expect(ignore.allMatches(output!), hasLength(1));
      });
    }

    test('without anything deprecated has no comment for it', () async {
      final output = await generateClub('''
@FireCollection('clubs')
class Club {
  const Club(this.id, this.name, {this.old});
  @deprecated
  final String id;
  $_name
  @FireField(ignore: true)
  @deprecated
  final int? old;
}
''');

      expect(output, isNot(contains('ignore_for_file')));
    });
  });

  test('the same input gives the same output in the same order', () async {
    const declarations = '''
@FireModel()
class B { const B(this.x); final int x; }
@FireCollection('a')
class A { const A(this.b); final B b; }
''';
    final first = await generateClub(declarations);

    expect(await generateClub(declarations), first);
    expect(
      RegExp(
        r'_\$(\w+)\(Map|_\$(\w+)\(FireDoc',
      ).allMatches(first!).map((match) => match[1] ?? match[2]),
      ['BFromMap', 'AFromDoc'],
    );
  });

  group('the output compiles for', () {
    for (final shown in ['Place', 'Place, PlaceFireModel, PlaceFieldRef']) {
      test('nested models of a library that shows $shown', () async {
        const place = '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
part 'place.g.dart';
enum Zone { north }
@FireModel()
class Place {
  const Place(this.zone, {this.inner});
  final Zone zone;
  final Place? inner;
}
''';

        expect(
          await problemsOf({
            clubPath: clubLibrary(
              r'''
@FireCollection('clubs/{clubId}/posts')
class Post {
  const Post({this.id, this.place, this.other = const [], this.zone = low});
  factory Post.fromDoc(FireDoc doc) => _$PostFromDoc(doc);
  static const low = o.Zone.north;
  final String? id;
  final Place? place;
  final List<o.Place> other;
  final o.Zone zone;
  Map<String, Object?> toMap() => _$PostToMap(this);
}
''',
              imports:
                  "import 'place.dart' show $shown;\n"
                  "import 'place.dart' as o;",
            ),
            'app|lib/place.dart': place,
          }),
          isEmpty,
        );
      });
    }

    test('a class that freezed completes', () async {
      expect(
        await problemsOf({
          clubPath: clubLibrary(r'''
@FireCollection('clubs')
abstract class Club with _$Club {
  const factory Club({required String id, int? level}) = _Club;
  factory Club.fromDoc(FireDoc doc) => _$ClubFromDoc(doc);
  const Club._();
  Map<String, Object?> toMap() => _$ClubToMap(this);
}

// What freezed writes.
mixin _$Club {
  String get id;
  int? get level;
}
class _Club extends Club {
  const _Club({required this.id, this.level}) : super._();
  @override
  final String id;
  @override
  final int? level;
}
'''),
        }),
        isEmpty,
      );
    });

    test('a default value with a dot shorthand', () async {
      expect(
        await problemsOf({
          clubPath: clubLibrary('''
enum Level { low }
@FireModel()
class Club {
  const Club({this.level = .low});
  final Level? level;
}
'''),
        }),
        isEmpty,
      );
    });

    for (final name in [
      'doc',
      'map',
      'place',
      'fields',
      'value',
      'model',
      'key',
    ]) {
      test('a library that uses the name $name itself', () async {
        const other = '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
part 'other.g.dart';
enum Zone { north }
@FireModel()
class Place {
  const Place(this.zone);
  final Zone zone;
}
''';
        String models(String declaration, String defaultCode, String prefix) =>
            clubLibrary('''
@FireCollection('clubs')
class Club {
  const Club(this.zones, [this.places = const {}, this.size = $defaultCode]);
  final List<${prefix}Zone?> zones;
  final Map<String, ${prefix}Place> places;
  final int size;
  static Club read(FireDoc snapshot) => _\$ClubFromDoc(snapshot);
  Map<String, Object?> write() => _\$ClubToMap(this);
}
@FireModel()
class Inner {
  const Inner(this.near, {this.size = $defaultCode});
  final ${prefix}Place? near;
  final int? size;
}
$declaration
''', imports: "import 'other.dart' ${prefix.isEmpty ? '' : 'as $name'};");

        for (final library in [
          models('const $name = 1;', name, ''),
          models('', '0', '$name.'),
        ]) {
          expect(
            await problemsOf({clubPath: library, 'app|lib/other.dart': other}),
            isEmpty,
          );
        }
      });
    }

    test('models called Set and List', () async {
      expect(
        await problemsOf({
          clubPath: clubLibrary('''
@FireCollection('sets')
class Set {
  const Set(this.id, this.repetitions);
  final String id;
  final int repetitions;
}
@FireCollection('lists')
class List {
  const List(this.id, this.titles);
  final String id;
  final Map<String, String> titles;
}
'''),
        }),
        isEmpty,
      );
    });

    test('a library that imports a class with the name of its own', () async {
      expect(
        await problemsOf({
          clubPath: clubLibrary('''
@FireCollection('clubs')
class Club { const Club(this.name); final String name; }
''', imports: "import 'other.dart';"),
          'app|lib/other.dart': '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
part 'other.g.dart';
class ClubFields {}
@FireModel()
class Place { const Place(this.city); final String city; }
''',
        }),
        isEmpty,
      );
    });

    test('a model with a dollar sign in its name', () async {
      const declarations = r'''
@FireCollection('clubs')
class Club$Data {
  const Club$Data(this.name);
  factory Club$Data.fromDoc(FireDoc doc) => _$Club$DataFromDoc(doc);
  final String name;
  Map<String, Object?> toMap() => _$Club$DataToMap(this);
}
@FireModel()
class $Box {
  const $Box(this.name);
  final String name;
}
''';

      expect(
        await generateClub(declarations),
        contains(r"FireMapReader(r'Club$Data', $doc.data)"),
      );
      expect(await problemsOf({clubPath: clubLibrary(declarations)}), isEmpty);
    });
  });
}
