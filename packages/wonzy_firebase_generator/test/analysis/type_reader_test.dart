import 'package:test/test.dart';

import 'package:wonzy_firebase_generator/src/specs.dart';

import '../support/analysis.dart';

/// Used as the types of fields.
const _types = '''
enum Color { red, green }
enum Setting<T> { dark<bool>(), size<int>() }
enum Range<T extends num> { low<int>() }

@FireModel()
class Address {
  const Address(this.city);
  final String city;
}

class Plain {}
''';

const _place = {
  'app|lib/place.dart': '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
@FireModel()
class Place {
  const Place(this.name);
  final String name;
}
''',
  'app|lib/places.dart': "export 'place.dart' hide Other;",
  'app|lib/some.dart': "export 'place.dart' show Place;",
  'app|lib/other.dart': '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
@FireModel()
class Place {
  const Place(this.size);
  final int size;
}
''',
  'app|lib/others.dart': "export 'others.dart'; export 'other.dart';",
  'app|lib/plain.dart': 'class Place {}',
};

/// The spec of a field with the type [type].
Future<String> _read(
  String type, {
  String imports = '',
  Map<String, String> others = const {},
}) async {
  final specs = await specsOf(
    '''
@FireCollection('clubs')
class Club {
  const Club(this.value);
  final $type value;
}
$_types
''',
    imports: imports,
    others: others,
  );
  return describe(specs.first.fields.single.type);
}

const _movieCollection = {
  'app|lib/collection.dart': '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
part 'collection.g.dart';
@FireModel()
class MovieCollection { const MovieCollection(this.name); final String name; }
typedef Next = MovieCollection;
enum ShowFields { first, last }
''',
  'app|lib/collection.g.dart': '''
part of 'collection.dart';
class MovieCollectionFieldRef {}
extension MovieCollectionFireModel on MovieCollection {}
''',
};

void main() {
  test('the code of a type has import prefixes and no dynamic', () async {
    const codes = {
      'String': 'String',
      'DateTime?': 'DateTime?',
      'List<int?>?': 'List<int?>?',
      'Set<Color>': 'Set<Color>',
      'Map<String, c.Blob?>': 'Map<String, c.Blob?>',
      'c.GeoPoint': 'c.GeoPoint',
      'c.DocumentReference': 'c.DocumentReference<Object?>',
      'c.DocumentReference<Map<String, dynamic>>?':
          'c.DocumentReference<Map<String, Object?>>?',
      'Setting<Object?>': 'Setting<Object?>',
      'Setting<dynamic>': 'Setting<Object?>',
      'Range<num>': 'Range<num>',
      'Address?': 'Address?',
    };
    for (final MapEntry(key: type, value: code) in codes.entries) {
      final specs = await specsOfLibrary('''
import 'package:cloud_firestore/cloud_firestore.dart' as c;
import 'package:wonzy_firebase/wonzy_firebase.dart';
@FireModel()
class Club {
  const Club(this.value);
  final $type value;
}
$_types
''');

      expect(codeOf(specs.first.fields.single.type), code);
    }
  });

  group('an imported class with the name of a generated one', () {
    for (final type in [
      'MovieCollection?',
      'Map<String, List<MovieCollection>>',
      'Next',
      'ShowFields',
    ]) {
      test('is a build error for the type $type', () async {
        final isShow = type == 'ShowFields';
        final name = isShow ? type : 'MovieCollection';
        final model = isShow ? 'Show' : 'Movie';

        await expectInvalid(
          '''
@FireCollection('movies')
class Movie { const Movie(this.next); final $type next; }
@FireCollection('shows')
class Show { const Show(this.name); final String name; }
''',
          imports: "import 'collection.dart';",
          others: _movieCollection,
          problem:
              'Movie.next needs the `$name` of package:app/collection.dart, '
              'but this is also the name of a class that is generated for '
              '$model.',
          fix: 'Import `$name` with a prefix, or rename $model.',
          element: 'next',
        );
      });
    }

    for (final import in [
      '',
      "import 'collection.dart';",
      "import 'collection.dart' hide MovieCollection;",
    ]) {
      test('has a name with a prefix next to "$import"', () async {
        final models = await specsOf(
          '''
@FireCollection('movies')
class Movie { const Movie(this.next); final c.MovieCollection? next; }
''',
          imports: "$import import 'collection.dart' as c;",
          others: _movieCollection,
        );

        final type = models.single.fields.single.type;
        expect(describe(type), 'model c.MovieCollection?');
      });
    }
  });

  test('a type of the SDK that the library does not import', () async {
    await expectLater(
      specsOfLibrary(
        '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
import 'point.dart';
@FireModel()
class Club { const Club(this.value); final Point value; }
''',
        others: {
          'app|lib/point.dart': '''
import 'package:cloud_firestore/cloud_firestore.dart';
typedef Point = GeoPoint;
''',
        },
      ),
      throwsInvalid(
        problem:
            'Club.value needs `GeoPoint`, which its library does not import.',
        fix: 'Import package:cloud_firestore/cloud_firestore.dart.',
        element: 'value',
      ),
    );
  });

  const types = {
    'String': 'string',
    'int': 'integer',
    'double': 'decimal',
    'num': 'number',
    'bool': 'boolean',
    'DateTime': 'dateTime',
    'GeoPoint': 'geoPoint',
    'Blob': 'blob',
    'DocumentReference<Map<String, dynamic>>': 'reference',
    'DocumentReference<Map<String, Object?>>': 'reference',
    'DocumentReference<Object?>': 'reference',
    'DocumentReference': 'reference',
    'Color': 'enum Color',
    'Setting<dynamic>': 'enum Setting',
    'Setting<Object?>': 'enum Setting',
    'Range<num>': 'enum Range',
    'Address': 'model Address',
    'List<String>': 'List<string>',
    'Set<Color>': 'Set<enum Color>',
    'Map<String, int>': 'Map<integer>',
    'List<Map<String, List<Address?>>>': 'List<Map<List<model Address?>>>',
  };
  for (final MapEntry(key: type, value: expected) in types.entries) {
    test('$type and its nullable form are supported', () async {
      expect(await _read(type), expected);
      expect(await _read('$type?'), '$expected?');
    });
  }

  test('an alias stands for its type', () async {
    expect(
      await _read(
        'Names',
        imports: "import 'names.dart';",
        others: {'app|lib/names.dart': 'typedef Names = List<String>;'},
      ),
      'List<string>',
    );
  });

  test('a type of another library keeps its import prefix', () async {
    const others = {
      'app|lib/other.dart': '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
enum Level { low }
@FireModel()
class Place {
  const Place(this.name);
  final String name;
}
''',
    };

    expect(
      await _read('Level', imports: "import 'other.dart';", others: others),
      'enum Level',
    );
    expect(
      await _read(
        'o.Level',
        imports: "import 'other.dart' as o;",
        others: others,
      ),
      'enum o.Level',
    );
    expect(
      await _read(
        'o.Place',
        imports: "import 'other.dart' as o;",
        others: others,
      ),
      'model o.Place',
    );
  });

  group('a model is taken from an import that shows its generated code:', () {
    const names = {
      "import 'place.dart' show Place, PlaceFireModel, PlaceFieldRef;": 'Place',
      "import 'place.dart' hide Other;": 'Place',
      "import 'place.dart' show Place; import 'places.dart';": 'Place',
      "import 'place.dart' show Place; import 'places.dart' as o;": 'o.Place',
      "import 'place.dart' as a show Place; import 'place.dart' as b;":
          'b.Place',
      "import 'place.dart'; import 'others.dart' as o;": 'Place',
      "import 'place.dart'; "
              "import 'others.dart' hide Place, PlaceFireModel, PlaceFieldRef;":
          'Place',
      "import 'place.dart'; import 'plain.dart' hide Place;": 'Place',
    };
    for (final MapEntry(key: import, value: code) in names.entries) {
      test(import, () async {
        expect(
          // An alias has the same type under every import.
          await _read(
            'Near',
            imports: "$import import 'near.dart';",
            others: {
              ..._place,
              'app|lib/near.dart': "import 'place.dart'; typedef Near = Place;",
            },
          ),
          'model $code',
        );
      });
    }
  });

  test('a model hides one of the same name that its library exports', () async {
    expect(
      await _read(
        'Place',
        imports: "import 'own.dart';",
        others: {
          ..._place,
          'app|lib/own.dart':
              "export 'place.dart'; ${_place['app|lib/other.dart']}",
        },
      ),
      'model Place',
    );
  });

  group('a build error names the field for', () {
    Future<void> expectUnsupported(
      String type, {
      required String problem,
      required String fix,
      String imports = '',
      Map<String, String> others = const {},
    }) => expectLater(
      _read(type, imports: imports, others: others),
      throwsInvalid(problem: problem, fix: fix, element: 'value'),
    );

    const useSupported =
        'Use a supported type, or exclude the field with '
        '@FireField(ignore: true).';
    const unsupported = {
      'RegExp': '`RegExp`',
      'Object': '`Object`',
      'Object?': '`Object?`',
      'dynamic': '`dynamic`',
      'Timestamp': '`Timestamp`',
      'Duration?': '`Duration?`',
      'Iterable<int>': '`Iterable<int>`',
      '(int, int)': '`(int, int)`',
      'void Function()': '`void Function()`',
      'DocumentReference<Plain>': '`DocumentReference<Plain>`',
      'DocumentReference<Map<String, Object>>':
          '`DocumentReference<Map<String, Object>>`',
      'DocumentReference<Map<String, String?>>':
          '`DocumentReference<Map<String, String?>>`',
      'DocumentReference<Map<int, Object?>>':
          '`DocumentReference<Map<int, Object?>>`',
      'Map<int, String>': '`Map<int, String>`',
      'Map<String?, String>': '`Map<String?, String>`',
      'List<RegExp>': '`RegExp` in `List<RegExp>`',
      'Map<String, Set<RegExp>>': '`RegExp` in `Map<String, Set<RegExp>>`',
    };
    for (final MapEntry(key: type, value: text) in unsupported.entries) {
      test(type, () async {
        await expectUnsupported(
          type,
          problem: 'Club.value has the unsupported type $text.',
          fix: useSupported,
        );
      });
    }

    test('a class that is no model', () async {
      await expectUnsupported(
        'List<Plain>',
        problem:
            'Club.value has the unsupported type `Plain` in `List<Plain>`.',
        fix:
            'Annotate `Plain` with @FireModel(), or exclude the field with '
            '@FireField(ignore: true).',
      );
    });

    test('a class with documents of its own', () async {
      await expectInvalid(
        '''
@FireCollection('owners')
class Owner { const Owner(this.name); final String name; }
@FireModel()
class Club { const Club(this.owners); final List<Owner> owners; }
''',
        problem:
            'Club.owners has the unsupported type `Owner` in `List<Owner>`.',
        fix:
            'The documents of `Owner` have a collection of their own. Store '
            'their id as a String, copy what you need into a class with '
            '@FireModel(), or exclude the field with '
            '@FireField(ignore: true).',
        element: 'owners',
      );
    });

    test('a class of the package, used in its tests', () async {
      await expectLater(
        specsOfLibrary(
          '''
import 'package:app/plain.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';
@FireModel()
class Club { const Club(this.value); final Plain value; }
''',
          others: {'app|lib/plain.dart': 'class Plain {}'},
          path: 'app|test/club.dart',
        ),
        throwsInvalid(
          problem: 'Club.value has the unsupported type `Plain`.',
          fix:
              'Annotate `Plain` with @FireModel(), or exclude the field with '
              '@FireField(ignore: true).',
          element: 'value',
        ),
      );
    });

    for (final name in ['GeoPoint', 'DocumentReference<Object?>', 'DateTime']) {
      test('a class $name of somebody else', () async {
        final declaration = name.replaceFirst('<Object?>', '<T>');
        Future<void> expectPlain(String library, {required String fix}) =>
            expectUnsupported(
              'o.$name',
              problem: 'Club.value has the unsupported type `$name`.',
              fix: '$fix, or exclude the field with @FireField(ignore: true).',
              imports: "import '$library' as o;",
              others: {
                'app|lib/own.dart': 'class $declaration {}',
                'other|lib/other.dart': 'class $declaration {}',
              },
            );
        final className = name.replaceFirst('<Object?>', '');

        await expectPlain(
          'own.dart',
          fix: 'Annotate `$className` with @FireModel()',
        );
        await expectPlain(
          'package:other/other.dart',
          fix: 'Use a supported type',
        );
      });
    }

    for (final type in [
      'List<List<int>>',
      'List<Set<int>?>',
      'Set<List<int>>',
    ]) {
      test('$type, which Firestore cannot store', () async {
        await expectUnsupported(
          type,
          problem:
              'Club.value has the type `$type`, a list of lists, which '
              'Firestore cannot store.',
          fix:
              'Put the inner list into a class with @FireModel() or into a '
              'map, or exclude the field with @FireField(ignore: true).',
        );
      });
    }

    test('an enum with type arguments that its values do not have', () async {
      await expectUnsupported(
        'List<Setting<bool>>',
        problem:
            'Club.value has the type `Setting<bool>`, but `Setting.values` is '
            'a `List<Setting<dynamic>>`.',
        fix:
            'Use the type `Setting<dynamic>`, or exclude the field with '
            '@FireField(ignore: true).',
      );
    });

    for (final name in ['List', 'Set']) {
      test('a $name when its library has another one', () async {
        await expectInvalid(
          '''
class $name {}
@FireModel()
class Club { const Club(this.tags); final core.$name<String> tags; }
''',
          imports: "import 'dart:core';\nimport 'dart:core' as core;",
          problem:
              'Club.tags needs the `$name` of dart:core, but in its library '
              'this name means something else.',
          fix: 'Rename the other `$name`, or import it with a prefix.',
          element: 'tags',
        );
      });
    }

    test('a type that does not exist', () async {
      await expectUnsupported(
        'List<Missing>',
        problem: 'Club.value has a type that cannot be found.',
        fix:
            'Import it, or exclude the field with @FireField(ignore: true). A '
            'class that another generator writes cannot be the type of a '
            'field.',
      );
    });

    const hidden = {
      "import 'place.dart' show Place;": 'PlaceFireModel',
      "import 'place.dart' hide PlaceFireModel;": 'PlaceFireModel',
      "import 'some.dart';": 'PlaceFireModel',
      "import 'place.dart' show Place, PlaceFireModel;": 'PlaceFieldRef',
    };
    for (final MapEntry(key: import, value: name) in hidden.entries) {
      test('a model whose generated code is hidden by "$import"', () async {
        await expectUnsupported(
          'Place',
          problem:
              'Club.value needs `$name`, but the import of `Place` hides it.',
          fix: 'Add `$name` to the `show` of the import, or of the export.',
          imports: import,
          others: _place,
        );
      });
    }

    test('a model whose generated code has the name of another', () async {
      await expectUnsupported(
        'Place',
        problem:
            'Club.value needs `PlaceFireModel`, which exists in '
            'package:app/other.dart and in package:app/place.dart.',
        fix: 'Import `Place` with a prefix.',
        imports: "import 'place.dart'; import 'others.dart' hide Place;",
        others: _place,
      );
    });

    test('a model whose generated code its user hides', () async {
      await expectInvalid(
        '''
class PlaceFieldRef {}
@FireModel()
class Club { const Club(this.value); final Place value; }
''',
        problem:
            'Club.value needs `PlaceFieldRef`, which exists in '
            'package:app/club.dart and in package:app/place.dart.',
        fix: 'Import `Place` with a prefix.',
        element: 'value',
        imports: "import 'place.dart';",
        others: _place,
      );
    });

    test('a type that the library does not import', () async {
      await expectUnsupported(
        'Levels',
        problem: 'Club.value needs `Level`, which its library does not import.',
        fix: 'Import package:app/level.dart.',
        imports: "import 'levels.dart';",
        others: {
          'app|lib/level.dart': 'enum Level { low }',
          'app|lib/levels.dart':
              "import 'level.dart'; typedef Levels = List<Level>;",
        },
      );
    });
  });
}
