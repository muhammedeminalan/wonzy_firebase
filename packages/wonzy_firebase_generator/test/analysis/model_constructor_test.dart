import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

import '../support/analysis.dart';
import '../support/sources.dart';

/// The stored name of every field after its name in Dart.
Map<String, String> _storedNames(ModelSpec model) => {
  for (final field in model.fields) field.name: field.storedName,
};

List<String> _arguments(ModelSpec model) => [
  for (final argument in model.arguments) describeArgument(argument),
];

/// `class Club(final String name);` needs Dart 3.13. Both the SDK and the
/// analyzer that run this test may be older.
bool get _hasPrimaryConstructors {
  final minorVersion = int.parse(Platform.version.split('.')[1]);
  final parsed = parseString(
    content: 'class A(final int a);',
    throwIfDiagnostics: false,
  );
  return minorVersion >= 13 && parsed.errors.isEmpty;
}

void main() {
  group('the constructor', () {
    test('keeps default values and names their class', () async {
      final models = await specsOf('''
@FireModel()
class Club {
  const Club({this.level = lowest, this.tags = const [], this.city = other});
  static const lowest = 1;
  final int level;
  final List<String> tags;
  final String? city;
}
const other = 'x';
''');

      expect(_arguments(models.single), [
        'level: <level> or Club.lowest',
        'tags: <tags> or const []',
        'city: <city?> or other',
      ]);
    });

    test('may accept null for a field that is never null', () async {
      final models = await specsOf('''
@FireModel()
class Club {
  const Club({int? level}) : level = level ?? 1;
  final int level;
}
''');

      expect(_arguments(models.single), ['level: <level?>']);
      expect(describe(models.single.fields.single.type), 'integer');
    });

    test('may have optional parameters that are no field', () async {
      final models = await specsOf('''
@FireModel()
class Club {
  Club(this.name, {bool check = true, bool log = true, bool fast = true}) {
    if (fast) this.fast = fast;
  }
  final String name;
  void log() {}
  set fast(bool value) {}
}
''');

      expect(_arguments(models.single), ['<name>']);
    });

    for (final annotation in ['freezed', 'unfreezed', 'Freezed(equal: true)']) {
      test('of a class with @$annotation declares the fields', () async {
        final models = await specsOf(
          '@$annotation\n'
          r'''
@FireCollection('clubs')
abstract class Club with _$Club {
  const factory Club({
    required String id,
    @FireField(name: 'n') required String name,
    int? level,
  }) = _Club;
  factory Club.empty() => const Club(id: '', name: '');
  factory Club.fromJson(Map<String, Object?> json) => _$ClubFromJson(json);
}
''',
          imports: freezedImport,
          others: freezedSources,
        );

        expect(models.single.idField, 'id');
        expect(_storedNames(models.single), {'name': 'n', 'level': 'level'});
        expect(_arguments(models.single), [
          'id: <id>',
          'name: <name>',
          'level: <level?>',
        ]);
      });
    }

    test('of a factory declares what the class has as abstract', () async {
      final models = await specsOf('''
abstract interface class Named { String get name; }
@FireModel()
abstract class Club implements Named {
  const factory Club(String name, {int? level, bool log}) = _Club;
  const factory Club.low(String name) = _Club;
  int? get level;
}
class _Club implements Club {
  const _Club(this.name, {this.level, bool log = false});
  @override
  final String name;
  @override
  final int? level;
}
''');

      expect(_storedNames(models.single), {'name': 'name', 'level': 'level'});
      expect(_arguments(models.single), ['<name>', 'level: <level?>']);
    });

    for (final (unnamed, guest) in [
      ('= _Club;', '= _Club.guest;'),
      ('= Club._;', '= Club._guest;'),
      ('= p.Club.new;', '= p.Club.guest;'),
      ('=> Club._(name);', '= Club._guest;'),
    ]) {
      test('of a factory "$unnamed" next to "$guest"', () async {
        final models = await specsOf(
          '''
@FireModel()
class Club {
  factory Club(String name) $unnamed
  factory Club.guest() $guest
  const Club._(this.name);
  const Club._guest() : name = 'guest';
  final String name;
}
class _Club extends Club {
  const _Club(super.name) : super._();
  const _Club.guest() : super._guest();
}
''',
          imports: "import 'others.dart' as p;",
          others: {
            'app|lib/others.dart': '''
import 'club.dart' as club;
class Club implements club.Club {
  const Club(this.name);
  const Club.guest() : name = 'guest';
  final String name;
}
''',
          },
        );

        expect(_arguments(models.single), ['<name>']);
      });
    }

    test('of an abstract class with a factory that has a body', () async {
      final models = await specsOf('''
@FireModel()
abstract class Club {
  factory Club(String name) => _Club(name);
  factory Club.guest() = _Club.guest;
  String get name;
}
class _Club implements Club {
  const _Club(this.name);
  const _Club.guest() : name = 'guest';
  @override
  final String name;
}
''');

      expect(_arguments(models.single), ['<name>']);
    });

    test('of a class with a factory for one of its constructors', () async {
      final models = await specsOf(r'''
@FireModel()
class Club {
  const Club(this.name);
  const factory Club.guest(String first, String last) = Club._guest;
  const Club._guest(String first, String last) : name = '$first $last';
  final String name;
}
''');

      expect(_arguments(models.single), ['<name>']);
    });

    test('of a factory may have other optional parameters', () async {
      final models = await specsOf('''
@FireModel()
class Money {
  const Money._(this.cents);
  factory Money({int? cents, double? euros}) =>
      Money._(cents ?? (euros! * 100).round());
  final int cents;
}
''');

      expect(_storedNames(models.single), {'cents': 'cents'});
      expect(_arguments(models.single), ['cents: <cents?>']);
    });

    test('of a freezed class has the default values of @Default', () async {
      final models = await specsOf(
        r'''
@freezed
@FireModel()
abstract class Club with _$Club {
  const factory Club({
    @Assert('level > 0') @Default(3) int level,
    @Default([]) List<String> tags,
    @f.Default({'a': [1]}) Map<String, List<int>>? scores,
    @Default(Club.first) String name,
  }) = _Club;
  static const first = 'x';
}
''',
        imports:
            '$freezedImport\n'
            "import 'package:freezed_annotation/freezed_annotation.dart' as f;",
        others: freezedSources,
      );

      expect(_arguments(models.single), [
        'level: <level> or 3',
        'tags: <tags> or const []',
        "scores: <scores?> or const {'a' : [1]}",
        'name: <name> or Club.first',
      ]);
    });

    test('ignores a @Default of another package', () async {
      final models = await specsOf('''
class Default { const Default(this.value); final Object? value; }
@FireModel()
class Club {
  const Club({@deprecated @Default(3) this.level});
  final int? level;
}
''');

      expect(_arguments(models.single), ['level: <level?>']);
    });
  });

  if (_hasPrimaryConstructors) {
    test('reads the fields of a primary constructor', () async {
      final models = await specsOf('''
@FireCollection('clubs')
class const Club(
  @FireId() final String slug, {
  @FireField(name: 'n') required final String name,
  final int level = 1,
}) {
  String get upper => name.toUpperCase();
}
''');

      expect(models.single.idField, 'slug');
      expect(_storedNames(models.single), {'name': 'n', 'level': 'level'});
      expect(_arguments(models.single), [
        '<id>',
        'name: <name>',
        'level: <level> or 1',
      ]);
    });

    test('finds the place of a field in a primary constructor', () async {
      await expectInvalid(
        '''
@FireModel()
class const Club(final RegExp rules);
''',
        problem: 'Club.rules has the unsupported type `RegExp`.',
        fix:
            'Use a supported type, or exclude the field with '
            '@FireField(ignore: true).',
        element: 'rules',
      );
    });
  }

  group('an ignored field', () {
    test('is left out when it is optional', () async {
      final models = await specsOf('''
@FireModel()
class Club {
  const Club(this.name, {this.pattern, this.size = 1});
  final String name;
  @FireField(ignore: true)
  final RegExp? pattern;
  @FireField(ignore: true)
  final Object size;
}
''');

      expect(_storedNames(models.single), {'name': 'name'});
      expect(_arguments(models.single), ['<name>']);
    });

    test('gets null when it is required', () async {
      final models = await specsOf('''
@FireModel()
class Club {
  const Club(this.pattern, {required this.name, required this.other});
  final String name;
  @FireField(ignore: true)
  final RegExp? pattern;
  @FireField(ignore: true)
  final RegExp? other;
}
''');

      expect(_arguments(models.single), [
        'null',
        'name: <name>',
        'other: null',
      ]);
    });

    test('gets its default in front of a positional argument', () async {
      final models = await specsOf('''
@FireModel()
class Club {
  const Club([this.a = first, this.name = '', this.b]);
  static int first() => 1;
  @FireField(ignore: true)
  final int Function() a;
  final String name;
  @FireField(ignore: true)
  final int? b;
}
''');

      expect(_arguments(models.single), ['Club.first', "<name> or ''"]);
    });

    test('needs no constructor parameter and may be private', () async {
      final models = await specsOf('''
@FireModel()
class Club {
  Club(this.name);
  final String name;
  @FireField(ignore: true)
  late final int length = name.length;
  @FireField(ignore: true)
  int? _cache;
}
''');

      expect(_arguments(models.single), ['<name>']);
    });
  });
}
