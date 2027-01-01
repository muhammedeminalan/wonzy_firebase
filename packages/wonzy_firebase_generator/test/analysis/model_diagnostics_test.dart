import 'package:test/test.dart';

import '../support/analysis.dart';
import '../support/sources.dart';

const _chooseAccessor =
    "Choose one in the annotation, such as accessor: 'clubPosts'.";

void main() {
  test('an annotation on something that is no class', () async {
    await expectInvalid(
      '''
@FireModel()
enum Color { red }
''',
      problem: 'Color is not a class.',
      fix: 'Use @FireCollection and @FireModel on classes only.',
      element: 'Color',
    );
  });

  test('both annotations on one class', () async {
    await expectInvalid(
      '''
@FireCollection('clubs')
@FireModel()
class Club { const Club(this.name); final String name; }
''',
      problem: 'Club has both @FireCollection and @FireModel.',
      fix:
          'Keep one. A document that is copied into another one needs a class '
          'of its own, because the copy has no document id.',
      element: 'Club',
    );
  });

  test('an annotation with an error', () async {
    await expectInvalid(
      '''
@FireCollection(1)
class Club { const Club(this.name); final String name; }
''',
      problem: 'The annotation @FireCollection on Club has an error.',
      fix: 'Pass constant values of the types that it declares.',
      element: 'Club',
    );
  });

  for (final imports in [
    "import 'package:wonzy_firebase/wonzy_firebase.dart' as w;",
    "import 'package:wonzy_firebase/wonzy_firebase.dart' show FireModel;",
  ]) {
    test('the import "$imports"', () async {
      final prefix = imports.contains(' as ') ? 'w.' : '';

      await expectLater(
        specsOfLibrary('''
$imports
@${prefix}FireModel()
class Club { const Club(this.name); final String name; }
'''),
        throwsInvalid(
          problem:
              'The library of Club does not see `wonzyCodegenV1`, which '
              'generated code needs.',
          fix:
              'Import package:wonzy_firebase/wonzy_firebase.dart without a '
              'prefix and without `show`. Use the same minor version of '
              'wonzy_firebase and wonzy_firebase_generator.',
          element: 'Club',
        ),
      );
    });
  }

  const taken = {
    'abstract final class ClubFields { static const name = "name"; }':
        'ClubFields',
    'typedef ClubCollection = List<Club>;': 'ClubCollection',
    'extension ClubWonzyFire on Club {}': 'ClubWonzyFire',
    r'void _$ClubFromDoc() {}': r'_$ClubFromDoc',
    r'const _$ClubToMap = 1;': r'_$ClubToMap',
    'class PlaceFieldRef {}': 'PlaceFieldRef',
    'extension PlaceFireModel on Place {}': 'PlaceFireModel',
    r'void _$PlaceFromMap() {}': r'_$PlaceFromMap',
  };
  for (final MapEntry(key: declaration, value: name) in taken.entries) {
    test('the name of generated code in "$declaration"', () async {
      final model = name.contains('Club') ? 'Club' : 'Place';

      await expectInvalid(
        '''
$declaration
@FireCollection('clubs')
class Club { const Club(this.name); final String name; }
@FireModel()
class Place { const Place(this.city); final String city; }
''',
        problem:
            'The library of $model has `$name` already, which is the name of '
            'generated code.',
        fix:
            'Rename it, or rename $model: generated names start with the name '
            'of the model.',
        element: model,
      );
    });
  }

  const reserved = {
    'Typed': ('FireCollection("a")', 'TypedFields'),
    'Meta': ('FireCollection("a")', 'MetaFields'),
    'Fire': ('FireCollection("a")', 'FireCollection'),
    'List': ('FireModel()', 'ListFieldRef'),
  };
  for (final MapEntry(key: model, value: (annotation, name))
      in reserved.entries) {
    test('a model called $model', () async {
      await expectInvalid(
        '@$annotation class $model { const $model(this.x); final int x; }',
        problem:
            '`$name` would be generated for $model, but wonzy_firebase has '
            'this name already.',
        fix: 'Rename $model.',
        element: model,
      );
    });
  }

  for (final (name, owner) in [
    ('Map', 'dart:core'),
    ('MapEntry', 'dart:core'),
    ('FieldRef', 'wonzy_firebase'),
    ('FireDoc', 'wonzy_firebase'),
  ]) {
    for (final isModel in [true, false]) {
      test('${isModel ? 'a model' : 'another class'} called $name', () async {
        final model = isModel ? name : 'Club';

        await expectInvalid(
          '''
@FireModel()
class $model { const $model(this.x); final int x; }
${isModel ? '' : 'class $name {}'}
''',
          problem:
              'Generated code needs the `$name` of $owner, but in the library '
              'of $model this name means something else.',
          fix: 'Rename the other `$name`, or import it with a prefix.',
          element: model,
        );
      });
    }
  }

  test(
    'a class called FieldRules matters only to a model with a limit',
    () async {
      String library(String limit) =>
          '''
class FieldRules {}
@FireModel()
class Club { const Club(this.a); $limit final int a; }
''';

      expect(await specsOf(library('')), hasLength(1));
      await expectInvalid(
        library('@Min(1)'),
        problem:
            'Generated code needs the `FieldRules` of wonzy_firebase, but in '
            'the library of Club this name means something else.',
        fix: 'Rename the other `FieldRules`, or import it with a prefix.',
        element: 'Club',
      );
    },
  );

  test(
    'a class called FireTimes matters only to a collection without one',
    () async {
      const imports =
          "import 'package:wonzy_firebase/wonzy_firebase.dart' as w;";
      String library(String times) =>
          '''
class FireTimes {}
@FireCollection('clubs'$times)
class Club { const Club(this.a); final int a; }
''';

      expect(await specsOf(library(''), imports: imports), hasLength(1));
      await expectInvalid(
        library(', times: w.FireTimes.none'),
        imports: imports,
        problem:
            'Generated code needs the `FireTimes` of wonzy_firebase, but in '
            'the library of Club this name means something else.',
        fix: 'Rename the other `FireTimes`, or import it with a prefix.',
        element: 'Club',
      );
    },
  );

  test('an import that hides a name of generated code', () async {
    await expectLater(
      specsOfLibrary('''
import 'package:wonzy_firebase/wonzy_firebase.dart' hide FieldRef;
@FireModel()
class Club { const Club(this.name); final String name; }
'''),
      throwsInvalid(
        problem:
            'The library of Club does not see `FieldRef`, which generated '
            'code needs.',
        fix:
            'Import package:wonzy_firebase/wonzy_firebase.dart without a '
            'prefix and without `show`. Use the same minor version of '
            'wonzy_firebase and wonzy_firebase_generator.',
        element: 'Club',
      ),
    );
  });

  test('a path that is no collection', () async {
    await expectInvalid(
      '''
@FireCollection('clubs/{clubId}')
class Club { const Club(this.name); final String name; }
''',
      problem:
          'The path `clubs/{clubId}` of Club belongs to a document: a '
          'collection has an odd number of parts.',
      fix: "Write a path such as 'clubs' or 'clubs/{clubId}/posts'.",
      element: 'Club',
    );
  });

  test('an accessor that is no name', () async {
    await expectInvalid(
      '''
@FireCollection('clubs', accessor: 'my clubs')
class Club { const Club(this.name); final String name; }
''',
      problem: 'The accessor `my clubs` of Club is not a public Dart name.',
      fix: _chooseAccessor,
      element: 'Club',
    );
  });

  for (final path in ['2027', 'clubs/a/class', 'küme', 'a.b', '-a']) {
    test('the path "$path", which gives no accessor', () async {
      await expectInvalid(
        '''
@FireCollection('$path')
class Club { const Club(this.name); final String name; }
''',
        problem:
            'The path `$path` of Club does not end with a word that can be '
            'the name of its accessor.',
        fix: _chooseAccessor,
        element: 'Club',
      );
    });
  }

  for (final name in ['config', 'runBatch', 'nativeFirestore', 'hashCode']) {
    test('the accessor "$name", a member of WonzyFire', () async {
      for (final arguments in ["'$name'", "'clubs', accessor: '$name'"]) {
        await expectInvalid(
          '''
@FireCollection($arguments)
class Club { const Club(this.name); final String name; }
''',
          problem:
              'The accessor `$name` of Club is hidden by a member of '
              '`WonzyFire`.',
          fix: _chooseAccessor,
          element: 'Club',
        );
      }
    });
  }

  test('two collections with the same accessor', () async {
    await expectInvalid(
      '''
@FireCollection('clubs/{clubId}/posts')
class ClubPost { const ClubPost(this.text); final String text; }
@FireCollection('cities/{cityId}/posts')
class CityPost { const CityPost(this.text); final String text; }
''',
      problem: 'ClubPost and CityPost both have the accessor `posts`.',
      fix: _chooseAccessor,
      element: 'CityPost',
    );
  });

  for (final annotation in ["FireCollection('clubs')", 'FireModel()']) {
    test('a private class with @$annotation', () async {
      await expectInvalid(
        '@$annotation class _Club { const _Club(this.x); final int x; }',
        problem:
            '_Club is private, and so would be the classes that are generated '
            'for it.',
        fix: 'Make it public.',
        element: '_Club',
      );
    });
  }

  for (final (name, type, written) in [
    ('createdAt', 'int', 'DateTime'),
    ('updatedAt', 'String?', 'DateTime'),
    ('isDeleted', 'DateTime?', 'bool'),
    ('deletedAt', 'List<DateTime>', 'DateTime'),
    ('deletedBy', 'int?', 'String'),
  ]) {
    test('a field $name of the type $type', () async {
      await expectInvalid(
        '''
@FireCollection('clubs', softDelete: true)
class Club {
  const Club(this.value);
  @FireField(name: '$name')
  final $type value;
}
''',
        problem:
            'Club.value has the type `$type`, but the package writes a '
            '`$written` to `$name` of every document.',
        fix:
            'Use `$written?`, or store the field under another name with '
            '@FireField(name: ...).',
        element: 'value',
      );
    });
  }

  test('type parameters', () async {
    await expectInvalid(
      '''
@FireModel()
class Box<T> { const Box(this.value); final T value; }
''',
      problem:
          'Box has type parameters, so the types of its fields are not known.',
      fix: 'Remove them, or annotate a class without type parameters.',
      element: 'Box',
    );
  });

  test('a field of a superclass', () async {
    await expectInvalid(
      '''
class Root { Root(this.name); final String name; }
class Base extends Root { Base(super.name); }
@FireModel()
class Club extends Base { Club(super.name); }
''',
      problem: 'Club inherits the field `name` from Root.',
      fix: 'Declare it in Club: inherited fields are not supported.',
      element: 'Club',
    );
  });

  test('a field of a mixin', () async {
    await expectInvalid(
      '''
mixin Counted { int count = 0; }
@FireModel()
class Club with Counted { Club(this.name); final String name; }
''',
      problem: 'Club inherits the field `count` from Counted.',
      fix: 'Declare it in Club: inherited fields are not supported.',
      element: 'Club',
    );
  });

  test('no unnamed constructor', () async {
    await expectInvalid(
      '''
@FireModel()
class Club { const Club.of(this.name); final String name; }
''',
      problem: 'Club has no unnamed constructor.',
      fix: 'Add one with a parameter for every field.',
      element: 'Club',
    );
  });

  test('an abstract class', () async {
    await expectInvalid(
      '''
@FireModel()
abstract class Club { const Club(this.name); final String name; }
''',
      problem: 'Club is abstract, so generated code cannot create it.',
      fix: 'Annotate a class that can be created.',
      element: 'Club',
    );
  });

  test('a private field', () async {
    await expectInvalid(
      '''
@FireModel()
class Club { const Club(this._name); final String _name; }
''',
      problem: 'Club._name is private.',
      fix:
          'Make it public, or exclude the field with '
          '@FireField(ignore: true).',
      element: '_name',
    );
  });

  for (final code in [
    'Club(this.name, {int start = 1}) : level = start; final int level;',
    'Club(this.name); int level = 1;',
  ]) {
    test('a field without a constructor parameter in "$code"', () async {
      await expectInvalid(
        '''
@FireModel()
class Club {
  $code
  final String name;
}
''',
        problem: 'Club.level has no constructor parameter with the same name.',
        fix:
            'Add `this.level` to the constructor, or exclude the field with '
            '@FireField(ignore: true).',
        element: 'level',
      );
    });
  }

  test('a field with a fixed value', () async {
    await expectInvalid(
      '''
@FireModel()
class Club {
  Club(this.name);
  final String name;
  final int version = 1;
}
''',
      problem: 'Club.version has no constructor parameter with the same name.',
      fix:
          'Its value never changes: exclude the field with '
          '@FireField(ignore: true).',
      element: 'version',
    );
  });

  test('a required parameter without a field', () async {
    await expectInvalid(
      '''
@FireModel()
class Club {
  const Club(this.name, int size);
  final String name;
}
''',
      problem:
          'The constructor of Club needs `size`, but there is no field with '
          'this name.',
      fix: 'Name the parameter like its field, or make it optional.',
      element: 'size',
    );
  });

  test('a parameter with another type than its field', () async {
    await expectInvalid(
      '''
@FireModel()
class Club {
  const Club(List<String> names) : names = '';
  final String names;
}
''',
      problem:
          'Club.names has the type `String`, but its constructor parameter '
          'has the type `List<String>`.',
      fix: 'Use the same type for both.',
      element: 'names',
    );
  });

  test('an optional parameter without a default value', () async {
    await expectInvalid(
      r'''
@freezed
@FireModel()
abstract class Club with _$Club {
  const factory Club({@zero int level}) = _Club;
}
const zero = Default(0);
''',
      imports: freezedImport,
      others: freezedSources,
      problem:
          'Club.level is optional, but it has no default value in the '
          'constructor.',
      fix:
          'Make it required or nullable, or give it a default value. In a '
          'class of freezed, that is @Default(...).',
      element: 'level',
    );
  });

  const lost = {
    'a getter that hides an inherited field': '''
class Base { const Base({this.nick}); final String? nick; }
@FireModel()
class Club extends Base {
  const Club(this.name, {super.nick});
  final String name;
  @override
  String? get nick => super.nick?.trim();
}
''',
    'a getter of a private field': '''
@FireModel()
class Club {
  const Club(this.name, {String? nick}) : _nick = nick;
  final String name;
  @FireField(ignore: true)
  final String? _nick;
  String? get nick => _nick;
}
''',
    'a getter that a factory takes apart': r'''
@FireModel()
class Club {
  const Club._(this.first, this.last);
  factory Club({String first = '', String last = '', String? nick}) =>
      Club._(nick ?? first, last);
  final String first;
  final String last;
  String get nick => '$first $last';
}
''',
    'a getter of a parent, for a required parameter': '''
abstract class Base { String? get nick => null; }
@FireModel()
class Club extends Base {
  Club(this.name, String? nick);
  final String name;
}
''',
  };
  for (final MapEntry(key: label, value: declarations) in lost.entries) {
    test('a parameter with the name of $label', () async {
      await expectInvalid(
        declarations,
        problem:
            'Club.nick is not a field of Club, so what the constructor gets '
            'for it would not be stored.',
        fix: 'Declare `nick` as a field, or give the parameter another name.',
        element: 'nick',
      );
    });
  }

  const factories = {
    'a class with fields': '''
@FireModel()
class Club {
  const Club._(this.name);
  factory Club({required String name, required bool trim}) =>
      Club._(trim ? name.trim() : name);
  final String name;
}
''',
    'freezed that calls another one': r'''
@freezed
@FireModel()
abstract class Club with _$Club {
  factory Club({required bool trim}) => Club.of(trim ? 'a' : ' a ');
  const factory Club.of(String name) = _Club;
}
''',
  };
  for (final MapEntry(key: label, value: declarations) in factories.entries) {
    test('a parameter without a field, in a factory of $label', () async {
      await expectInvalid(
        declarations,
        imports: freezedImport,
        others: freezedSources,
        problem:
            'The constructor of Club needs `trim`, but there is no field with '
            'this name.',
        fix: 'Name the parameter like its field, or make it optional.',
        element: 'trim',
      );
    });
  }

  const unions = {
    'freezed': r'''
@freezed
@FireCollection('shapes')
sealed class Shape with _$Shape {
  const factory Shape({required String id, required double size}) = Circle;
  const factory Shape.named({required String id, String? label}) = Named;
}
''',
    'Dart': '''
@FireCollection('shapes')
sealed class Shape {
  const factory Shape(String id) = Circle;
  const factory Shape.named(String id, String label) = Named;
  String get id;
}
class Circle implements Shape {
  const Circle(this.id);
  @override
  final String id;
}
class Named implements Shape {
  const Named(this.id, this.label);
  @override
  final String id;
  final String label;
}
''',
  };

  for (final (names, constructors) in [
    (
      'a `Shape` or a `Named`',
      '''
  const Shape({required this.id});
  const factory Shape.named({required String id, String label}) = Named;
''',
    ),
    (
      'a `Shape` or a `Named`',
      '''
  const factory Shape.named({required String id, String label}) = Named;
  factory Shape({required String id}) => Shape._(id: id);
  const Shape._({required this.id});
''',
    ),
    (
      'a `Shape` or a `p.Shape`',
      '''
  const Shape({required this.id});
  const factory Shape.other({required String id}) = p.Shape;
''',
    ),
    (
      'a `p.Shape` or a `Named`',
      '''
  const factory Shape({required String id}) = p.Shape.round;
  const factory Shape.named({required String id, String label}) = Named.big;
''',
    ),
  ]) {
    test('a class that can be $names:\n$constructors', () async {
      await expectInvalid(
        '''
@FireCollection('shapes')
class Shape {
$constructors
  final String id;
}
class Named extends Shape {
  const Named({required super.id, this.label = ''});
  const Named.big({required super.id, this.label = 'big'});
  final String label;
}
''',
        imports: "import 'shapes.dart' as p;",
        others: {
          'app|lib/shapes.dart': '''
import 'club.dart' as club;
class Shape implements club.Shape {
  const Shape({required this.id});
  const Shape.round({required this.id});
  final String id;
}
''',
        },
        problem:
            'Shape can be $names, but only the fields of its unnamed '
            'constructor would be stored.',
        fix:
            'Use one class with the fields of all variants, and an enum that '
            'tells which one it is.',
        element: 'Shape',
      );
    });
  }

  for (final MapEntry(key: label, value: declarations) in unions.entries) {
    test('a class of $label with several variants', () async {
      await expectInvalid(
        declarations,
        imports: freezedImport,
        others: freezedSources,
        problem:
            'Shape can be a `Circle` or a `Named`, but only the fields of its '
            'unnamed constructor would be stored.',
        fix:
            'Use one class with the fields of all variants, and an enum that '
            'tells which one it is.',
        element: 'Shape',
      );
    });
  }

  test('an ignored field that the constructor needs', () async {
    await expectInvalid(
      '''
@FireModel()
class Club {
  const Club(this.name, this.pattern);
  final String name;
  @FireField(ignore: true)
  final RegExp pattern;
}
''',
      problem:
          'Club.pattern is ignored, but the constructor cannot leave it '
          'out.',
      fix: 'Give the parameter a default value or a type that can be null.',
      element: 'pattern',
    );
  });

  group('the name of a member of the generated fields,', () {
    Future<void> expectClash(String name, String annotation, String base) =>
        expectInvalid(
          '''
$annotation
class Club { const Club(this.$name); final String $name; }
''',
          problem:
              'Club.$name cannot become a getter of the generated fields: '
              '`$base` has a member `$name` already.',
          fix:
              'Give it another name in Dart and keep the stored one with '
              "@FireField(name: '$name').",
          element: name,
        );

    for (final name in ['documentId', 'hashCode', 'toString']) {
      test('$name, in a collection', () async {
        await expectClash(name, "@FireCollection('clubs')", 'TypedFields');
      });
    }

    for (final name in [
      'set',
      'delete',
      'ascending',
      'isIn',
      'pathOf',
      'hashCode',
    ]) {
      test('$name, in a map', () async {
        await expectClash(name, '@FireModel()', 'MapFieldRef');
      });
    }

    test('only where it is one', () async {
      final models = await specsOf('''
@FireCollection('clubs')
class Club {
  const Club(@FireId() this.documentId, this.set);
  final String documentId;
  final bool set;
}
@FireModel()
class Address {
  const Address(this.documentId, {this.isSet = false});
  final String documentId;
  @FireField(name: 'set')
  final bool isSet;
}
''');

      expect(models.first.fields.single.name, 'set');
      expect(models.last.fields.last.storedName, 'set');
    });
  });

  test('two fields with the same stored name', () async {
    await expectInvalid(
      '''
@FireModel()
class Club {
  const Club(this.name, this.title);
  final String name;
  @FireField(name: 'name')
  final String title;
}
''',
      problem: 'Club.name and Club.title are both stored as `name`.',
      fix: 'Give one of them another name with @FireField(name: ...).',
      element: 'title',
    );
  });

  for (final name in ['', '__name__']) {
    test('the stored name "$name"', () async {
      await expectInvalid(
        '''
@FireModel()
class Club {
  const Club(this.title);
  @FireField(name: '$name')
  final String title;
}
''',
        problem:
            'Club.title has the stored name `$name`, which Firestore does not '
            'allow.',
        fix: 'Use a name that is not empty and not like `__name__`.',
        element: 'title',
      );
    });
  }

  test('nothing to store', () async {
    await expectInvalid(
      '''
@FireCollection('clubs')
class Club { const Club(); }
''',
      problem: 'Club has no field that can be stored.',
      fix: 'Add a field and a constructor parameter with the same name.',
      element: 'Club',
    );
  });

  group('the document id', () {
    test('of a map', () async {
      await expectInvalid(
        '''
@FireModel()
class Club { const Club(this.slug); @FireId() final String slug; }
''',
        problem:
            'Club.slug has @FireId(), but a map inside of a document has no '
            'id.',
        fix: 'Remove @FireId().',
        element: 'slug',
      );
    });

    test('that is no String', () async {
      await expectInvalid(
        '''
@FireCollection('clubs')
class Club { const Club(this.slug); @FireId() final int slug; }
''',
        problem: 'Club.slug has the type `int`, but a document id is a String.',
        fix: 'Change the type to String.',
        element: 'slug',
      );
    });

    test('whose parameter has another type', () async {
      await expectInvalid(
        r'''
@FireCollection('clubs')
class Club {
  const Club({required int id}) : id = '$id';
  final String id;
}
''',
        problem:
            'Club.id has the type `String`, but its constructor parameter has '
            'the type `int`.',
        fix: 'Use the same type for both.',
        element: 'id',
      );
    });

    test('on two fields', () async {
      await expectInvalid(
        '''
@FireCollection('clubs')
class Club {
  const Club(this.a, this.b);
  @FireId()
  final String a;
  @FireId()
  final String b;
}
''',
        problem: 'Club has @FireId() on `a` and on `b`.',
        fix: 'Keep one: a document has one id.',
        element: 'b',
      );
    });

    test('that is a field too', () async {
      await expectInvalid(
        '''
@FireCollection('clubs')
class Club {
  const Club(this.slug);
  @FireId()
  @FireField(name: 'slug')
  final String slug;
}
''',
        problem: 'Club.slug has both @FireId() and @FireField().',
        fix: 'Keep one: the document id is not a field of the document.',
        element: 'slug',
      );
    });
  });

  test('an annotation on a field and on its parameter', () async {
    await expectInvalid(
      '''
@FireModel()
class Club {
  const Club(@FireField(name: 'a') this.name);
  @FireField(name: 'b')
  final String name;
}
''',
      problem: 'Club.name has @FireField twice.',
      fix: 'Keep the one on the field and remove it from the parameter.',
      element: 'name',
    );
  });
}
