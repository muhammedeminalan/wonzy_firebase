import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

import '../support/analysis.dart';

/// The stored name of every field after its name in Dart.
Map<String, String> _storedNames(ModelSpec model) => {
  for (final field in model.fields) field.name: field.storedName,
};

List<String> _arguments(ModelSpec model) => [
  for (final argument in model.arguments) describeArgument(argument),
];

void main() {
  test('reads the collection of the design', () async {
    final models = await specsOf('''
@FireCollection('clubs', softDelete: true)
class Club {
  const Club({required this.id, required this.name, required this.memberCount});

  @FireId()
  final String id;
  final String name;
  final int memberCount;
}
''');

    final club = models.single;
    expect(club.name, 'Club');
    expect(club.collection?.path.template, 'clubs');
    expect(club.collection?.softDelete, isTrue);
    expect(club.collection?.accessor, 'clubs');
    expect(club.idField, 'id');
    expect(_storedNames(club), {'name': 'name', 'memberCount': 'memberCount'});
    expect(_arguments(club), [
      'id: <id>',
      'name: <name>',
      'memberCount: <memberCount>',
    ]);
  });

  test('reads a subcollection with its accessor', () async {
    final models = await specsOf('''
@FireCollection('clubs/{clubId}/posts', accessor: 'clubPosts')
class Post {
  const Post(this.text);
  final String text;
}
''');

    final collection = models.single.collection;
    expect(collection?.path.parentIds, ['clubId']);
    expect(collection?.softDelete, isFalse);
    expect(collection?.accessor, 'clubPosts');
  });

  for (final (arguments, expected) in const [
    ('', ['createdAt', 'updatedAt']),
    ('times: FireTimes.both', ['createdAt', 'updatedAt']),
    ('times: FireTimes.created', ['createdAt']),
    ('times: FireTimes.updated', ['updatedAt']),
    ('times: FireTimes.none', <String>[]),
    (
      'times: FireTimes.updated, softDelete: true',
      ['updatedAt', 'isDeleted', 'deletedAt', 'deletedBy'],
    ),
  ]) {
    test('the package writes $expected with "$arguments"', () async {
      final models = await specsOf('''
@FireCollection('clubs', $arguments)
class Club {
  const Club(this.name);
  final String name;
}
''');

      expect(
        models.single.collection?.metaFields.map((field) => field.name),
        expected,
      );
    });
  }

  test('a time that the package does not write can have any type', () async {
    final models = await specsOf('''
@FireCollection('clubs', times: FireTimes.updated)
class Club {
  const Club(this.createdAt, this.updatedAt);
  final int createdAt;
  final DateTime? updatedAt;
}
''');

    expect(_storedNames(models.single), hasLength(2));
  });

  test('the accessor is the last part of the path as a Dart name', () async {
    const accessors = {
      'clubs': 'clubs',
      'clubs/{clubId}/posts': 'posts',
      'Club_members': 'clubMembers',
      'club-members of': 'clubMembersOf',
      'a/b/results2027': 'results2027',
    };
    for (final MapEntry(key: path, value: accessor) in accessors.entries) {
      final models = await specsOf('''
@FireCollection('$path')
class Club { const Club(this.name); final String name; }
''');

      expect(models.single.collection?.accessor, accessor);
    }
  });

  test('keeps the order of the declarations', () async {
    final models = await specsOf('''
@FireModel()
class B { const B(this.x); final int x; }
@FireCollection('a')
class A { const A({this.z = 0, this.y = 0}); final int y; final int z; }
@FireModel()
class C { const C(this.x); final int x; }
''');

    expect(models.map((model) => model.name), ['B', 'A', 'C']);
    expect(_storedNames(models[1]).keys, ['y', 'z']);
    expect(_arguments(models[1]), ['z: <z> or 0', 'y: <y> or 0']);
  });

  test('reads an annotation that is a constant', () async {
    final models = await specsOf('''
const clubs = FireCollection('clubs');
@clubs
class Club { const Club(this.name); final String name; }
''');

    expect(models.single.collection?.path.template, 'clubs');
  });

  test('ignores classes without an annotation of wonzy_firebase', () async {
    const own = '''
class FireCollection { const FireCollection(this.path); final String path; }
@FireCollection('clubs')
class Club<T> {}
@deprecated
class Other {}
''';
    const other = '''
import 'package:other/other.dart';
@FireCollection('clubs')
class Club<T> {}
@FireModel()
class Address<T> {}
''';

    expect(await specsOfLibrary(own), isEmpty);
    expect(
      await specsOfLibrary(
        other,
        others: {
          'other|lib/other.dart': '''
class FireCollection { const FireCollection(this.path); final String path; }
class FireModel { const FireModel(); }
''',
        },
      ),
      isEmpty,
    );
  });

  group('the document id', () {
    test('is the String named id', () async {
      final models = await specsOf('''
@FireCollection('clubs')
class Club {
  const Club(this.name, [this.id]);
  final String name;
  final String? id;
}
''');

      expect(models.single.idField, 'id');
      expect(_arguments(models.single), ['<name>', '<id>']);
    });

    test('has another name with @FireId', () async {
      final models = await specsOf('''
@FireCollection('clubs')
class Club {
  const Club({required this.slug, required this.id});
  @FireId()
  final String slug;
  final String id;
}
''');

      expect(models.single.idField, 'slug');
      expect(_storedNames(models.single), {'id': 'id'});
    });

    test('is not a field named id of another type', () async {
      final models = await specsOf('''
@FireCollection('clubs')
class Club { const Club(this.id); final int id; }
''');

      expect(models.single.idField, isNull);
      expect(_storedNames(models.single), {'id': 'id'});
    });

    test('is not a field named id that @FireField describes', () async {
      final models = await specsOf('''
@FireCollection('clubs')
class Club {
  const Club(this.id);
  @FireField(name: 'number')
  final String id;
}
''');

      expect(models.single.idField, isNull);
      expect(_storedNames(models.single), {'id': 'number'});
    });

    test('does not exist in a map', () async {
      final models = await specsOf('''
@FireModel()
class Address { const Address(this.id); final String id; }
''');

      expect(models.single.collection, isNull);
      expect(models.single.idField, isNull);
      expect(_storedNames(models.single), {'id': 'id'});
    });

    test('can be all that a document has', () async {
      final models = await specsOf('''
@FireCollection('followers')
class Follower { const Follower(this.id); final String id; }
''');

      expect(models.single.fields, isEmpty);
      expect(_arguments(models.single), ['<id>']);
    });
  });

  test('only documents have fields that the package writes', () async {
    final models = await specsOf('''
@FireModel()
class Visit { const Visit(this.createdAt); final int createdAt; }
@FireCollection('clubs')
class Club {
  const Club(this.createdAt, this.isDeleted, this.deletedAt, this.deletedBy);
  final DateTime createdAt;
  final int isDeleted;
  final int deletedAt;
  final int deletedBy;
}
''');

    expect(models.map((model) => model.fields.length), [1, 4]);
  });

  test('reads annotations of a parameter like those of its field', () async {
    final models = await specsOf('''
@FireCollection('clubs')
class Club {
  const Club(@FireId() this.slug, @FireField(name: 'n') this.name);
  final String slug;
  final String name;
}
''');

    expect(models.single.idField, 'slug');
    expect(_storedNames(models.single), {'name': 'n'});
  });

  test('leaves out what is not an instance field', () async {
    final models = await specsOf('''
@FireModel()
class Club {
  const Club(this.name);
  static const limit = 3;
  static int count = 0;
  final String name;
  String get upper => name.toUpperCase();
  set lower(String value) {}
}
''');

    expect(_storedNames(models.single), {'name': 'name'});
  });

  test('accepts parents and interfaces without public fields', () async {
    final models = await specsOf('''
abstract class Equatable { int get props; int? _cache; static int all = 0; }
mixin Hash { int get hash => 1; }
abstract class HasName { late final String name; }
@FireModel()
class Club extends Equatable with Hash implements HasName {
  Club(this.name);
  @override
  final String name;
  @override
  int get props => 1;
}
''');

    expect(_storedNames(models.single), {'name': 'name'});
  });

  test('accepts an inherited field that the class declares again', () async {
    final models = await specsOf('''
class Base { const Base(this.name); final String name; }
@FireModel()
class Club extends Base {
  const Club(this.name) : super(name);
  @override
  final String name;
}
''');

    expect(_storedNames(models.single), {'name': 'name'});
  });
}
