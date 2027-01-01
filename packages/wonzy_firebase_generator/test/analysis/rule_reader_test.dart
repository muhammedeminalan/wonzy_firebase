import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

import '../support/analysis.dart';
import '../support/sources.dart';

/// Such as `name: 1..5, length 1..20`. A limit that is missing is empty.
String _describe(FieldSpec field) {
  final LimitsSpec(:min, :max, :maxLength, :isNotEmpty) = field.limits;
  return '${field.name}: ${min ?? ''}..${max ?? ''}, '
      'length ${isNotEmpty ? 1 : ''}..${maxLength ?? ''}';
}

void main() {
  Future<List<String>> limitsOf(
    String declarations, {
    String imports = '',
    Map<String, String> others = const {},
  }) async {
    final specs = await specsOf(declarations, imports: imports, others: others);
    return specs.first.fields.map(_describe).toList();
  }

  group('limits', () {
    test('are read from fields of every type that can have them', () async {
      final limits = await limitsOf('''
const grown = Min(18);
@FireModel()
class Club {
  const Club(this.a, this.b, this.c, this.d, this.e, this.f, this.g, this.h);
  @Min(-1) @Max(1.5) final int a;
  @Min(0.5) final double? b;
  @grown final num c;
  @NotEmpty() @MaxLength(20) final String d;
  @MaxLength(1) final String? e;
  @NotEmpty() final List<String> f;
  @MaxLength(2) final Set<String>? g;
  @NotEmpty() @MaxLength(3) final Map<String, int> h;
}
''');

      expect(limits, [
        'a: -1..1.5, length ..',
        'b: 0.5.., length ..',
        'c: 18.., length ..',
        'd: .., length 1..20',
        'e: .., length ..1',
        'f: .., length 1..',
        'g: .., length ..2',
        'h: .., length 1..3',
      ]);
    });

    test('can be one number', () async {
      final limits = await limitsOf('''
@FireModel()
class Club {
  const Club(this.a);
  @Min(2) @Max(2) final int a;
}
''');

      expect(limits, ['a: 2..2, length ..']);
    });

    test('are read from parameters', () async {
      final limits = await limitsOf('''
@FireModel()
class Club {
  const Club(@MaxLength(4) this.name, {@Min(1) this.level = 1});
  @NotEmpty() final String name;
  final int level;
}
''');

      expect(limits, ['name: .., length 1..4', 'level: 1.., length ..']);
    });

    test('can have a fraction', () async {
      final limits = await limitsOf('''
@FireModel()
class Club {
  const Club(this.a, this.b);
  @Min(1.2) @Max(2.8) final int a;
  @Min(1.2) @Max(1.8) final double b;
}
''');

      expect(limits, ['a: 1.2..2.8, length ..', 'b: 1.2..1.8, length ..']);
    });

    test('are repeated by a class that overrides the field', () async {
      final limits = await limitsOf('''
@FireModel()
class Club extends Base {
  const Club(this.a) : super(a);
  @override
  @Max(9)
  final int a;
}
class Base { const Base(this.a); @Max(5) final int a; }
''');

      expect(limits, ['a: ..9, length ..']);
    });

    test('are read from a class of freezed', () async {
      final limits = await limitsOf(
        r'''
@FireModel()
@freezed
abstract class Club with _$Club {
  const factory Club({@Min(1) required int level}) = _Club;
}
mixin _$Club { int get level; }
class _Club implements Club {
  const _Club({@Min(1) required this.level});
  @override
  @Min(1)
  final int level;
}
''',
        imports: freezedImport,
        others: freezedSources,
      );

      expect(limits, ['level: 1.., length ..']);
    });
  });

  group('a model has rules', () {
    Future<Map<String, bool>> rulesOf(
      String declarations, {
      String imports = '',
      Map<String, String> others = const {},
    }) async => {
      for (final spec in await specsOf(
        declarations,
        imports: imports,
        others: others,
      ))
        spec.name: spec.hasRules,
    };

    test('when a field or a model inside of it has a limit', () async {
      final rules = await rulesOf('''
@FireModel()
class Own { const Own(@Min(1) this.a); final int a; }
@FireModel()
class Deep { const Deep(this.a); final Map<String, List<Own?>> a; }
@FireModel()
class Deeper { const Deeper(this.a, this.b); final Deeper? a; final Deep b; }
@FireModel()
class Loop { const Loop(this.a); final Pool? a; }
@FireModel()
class Pool { const Pool(this.a); final Loop? a; }
''');

      expect(rules, {
        'Own': true,
        'Deep': true,
        'Deeper': true,
        'Loop': false,
        'Pool': false,
      });
    });

    test('when it is in another library', () async {
      final [club, ...] = await specsOf(
        '''
@FireCollection('clubs')
class Club {
  const Club(this.place, this.plain);
  final Place place;
  final List<Plain> plain;
}
''',
        imports: "import 'place.dart';",
        others: {
          'app|lib/place.dart': '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
part 'place.g.dart';
@FireModel()
class Place { const Place(this.city); @NotEmpty() final String city; }
@FireModel()
class Plain { const Plain(this.city); final String city; }
''',
          'app|lib/place.g.dart': '''
part of 'place.dart';
class PlaceFieldRef {}
extension PlaceFireModel on Place {}
class PlainFieldRef {}
extension PlainFireModel on Plain {}
''',
        },
      );

      expect(club.fields.map((field) => field.type), [
        isA<ModelTypeSpec>().having((it) => it.hasRules, 'hasRules', isTrue),
        isA<ListTypeSpec>().having(
          (it) => it.item,
          'item',
          isA<ModelTypeSpec>().having((it) => it.hasRules, 'hasRules', isFalse),
        ),
      ]);
    });
  });

  group('a build error names', () {
    Future<void> expectField(
      String field, {
      required String problem,
      required String fix,
    }) => expectInvalid(
      '''
enum Color { red }
@FireModel()
class Place { const Place(this.city); final String city; }
@FireCollection('clubs', softDelete: true)
class Club {
  const Club({required this.a, this.id = '', this.deletedBy});
  $field
  ${field.contains(' id;') ? '' : 'final String id;'}
  ${field.contains(' deletedBy;') ? '' : 'final String? deletedBy;'}
  ${field.contains(' a;') ? '' : 'final int a;'}
}
''',
      problem: problem,
      fix: fix,
      element: RegExp(r'(\w+);$').firstMatch(field)!.group(1)!,
    );

    for (final type in [
      'String',
      'List<int>',
      'Map<String, int>',
      'bool',
      'DateTime?',
      'Color',
      'Place',
    ]) {
      for (final name in ['Min', 'Max']) {
        test('@$name on the type $type', () async {
          await expectField(
            '@$name(1) final $type a;',
            problem: 'Club.a has @$name, but the type `$type` is no number.',
            fix: 'Remove it: it is for an int, a double or a num.',
          );
        });
      }
    }

    for (final type in ['int', 'bool', 'DateTime', 'Blob?', 'Color', 'Place']) {
      for (final name in ['MaxLength', 'NotEmpty']) {
        test('@$name on the type $type', () async {
          await expectField(
            '@$name(${name == 'MaxLength' ? 1 : ''}) final $type a;',
            problem: 'Club.a has @$name, but the type `$type` has no length.',
            fix: 'Remove it: it is for a String, a List, a Set or a Map.',
          );
        });
      }
    }

    for (final MapEntry(key: limit, value: text) in {
      '@Min(double.infinity)': 'Infinity',
      '@Max(double.nan)': 'NaN',
    }.entries) {
      test('the limit $limit', () async {
        await expectField(
          '$limit final double a;',
          problem:
              'Club.a has the limit $text, which is no number to compare with.',
          fix: 'Use a finite number, or remove the annotation.',
        );
      });
    }

    for (final limit in [
      'MaxLength(kIsWeb ? 5 : 10)',
      'MaxLength(limit)',
      "MaxLength(bool.fromEnvironment('dart.library.js_util') ? 5 : 10)",
    ]) {
      test('a limit that is not known yet: $limit', () async {
        await expectInvalid(
          '''
const kIsWeb = bool.fromEnvironment('dart.library.js_util');
const int limit = kIsWeb ? 5 : 10;
@FireModel()
class Club { const Club(this.a); @$limit final String a; }
''',
          problem:
              'Club.a has @MaxLength with a value that is not known when the '
              'code is generated.',
          fix:
              'Pass a number. A value such as `kIsWeb` is known only when the '
              'app is compiled, and generated code does not exist yet.',
          element: 'a',
        );
      });
    }

    for (final (place, element, fix) in [
      (
        'const Club(this.a); const Club.small(@Max(5) this.a); final int a;',
        'a',
        'Move it to the field, or to the unnamed constructor.',
      ),
      (
        'const Club(this.a); const Club.small(@Max(5) this.a); '
            '@Max(9) final int a;',
        'a',
        'Move it to the field, or to the unnamed constructor.',
      ),
      (
        'const Club(this.a, {@Max(5) int b = 1}); final int a;',
        'b',
        'Remove it: the generator stores no field of this name.',
      ),
      (
        'const Club(this.a); final int a; @Max(5) static const b = 1;',
        'b',
        'Remove it: the generator stores no field of this name.',
      ),
    ]) {
      test('a limit where nobody reads it: $place', () async {
        await expectInvalid(
          '@FireModel()\nclass Club { $place }',
          problem: 'Club.$element has @Max at a place where it has no effect.',
          fix: fix,
          element: element,
        );
      });
    }

    test('a limit of a field that is overridden', () async {
      await expectInvalid(
        '''
class Base { const Base(this.a); @Max(5) final int a; }
@FireModel()
class Club extends Base {
  const Club(this.a) : super(a);
  @override
  final int a;
}
''',
        problem: 'Club.a has no @Max, but the field of Base has one.',
        fix: 'Repeat it here: only annotations of Club are read.',
        element: 'a',
      );
    });

    test('a limit of the class that a factory creates', () async {
      await expectInvalid(
        '''
@FireModel()
abstract class Club {
  const factory Club(int a) = _Club;
  int get a;
}
class _Club implements Club {
  const _Club(this.a);
  @override
  @Max(5)
  final int a;
}
''',
        problem: 'Club.a has no @Max, but the field of _Club has one.',
        fix: 'Repeat it here: only annotations of Club are read.',
        element: 'a',
      );
    });

    test('limits that no int fulfils', () async {
      await expectField(
        '@Min(1.2) @Max(1.8) final int a;',
        problem:
            'Club.a must be at least 1.2 and at most 1.8, which no int is.',
        fix: 'Correct @Min or @Max.',
      );
    });

    test('limits that no number fulfils', () async {
      await expectField(
        '@Min(2) @Max(1.5) final int a;',
        problem: 'Club.a must be at least 2 and at most 1.5, which no int is.',
        fix: 'Correct @Min or @Max.',
      );
    });

    test('a length of 0', () async {
      await expectField(
        '@MaxLength(0) final String a;',
        problem: 'Club.a has @MaxLength(0), so it would always be empty.',
        fix: 'Use 1 or more.',
      );
    });

    for (final (field, name, annotation) in [
      ('@NotEmpty() final String id;', 'id', 'NotEmpty'),
      ('@FireId() @MaxLength(3) final String id;', 'id', 'MaxLength'),
      ('@FireField(ignore: true) @Min(1) final int a;', 'a', 'Min'),
      ('@NotEmpty() final String? deletedBy;', 'deletedBy', 'NotEmpty'),
    ]) {
      test('a limit that no write can break: $field', () async {
        await expectField(
          field,
          problem:
              'Club.$name has @$annotation, but a write does not contain it.',
          fix:
              'Remove the annotation. Only fields that the model stores have '
              'one.',
        );
      });
    }

    test('an annotation that is there twice', () async {
      await expectField(
        '@Min(1) @Min(2) final int a;',
        problem: 'a has @Min twice.',
        fix: 'Keep one.',
      );
    });

    test('an annotation on a field and on its parameter', () async {
      await expectInvalid(
        '''
@FireModel()
class Club {
  const Club(@Min(2) this.level);
  @Min(1) final int level;
}
''',
        problem: 'Club.level has @Min twice.',
        fix: 'Keep the one on the field and remove it from the parameter.',
        element: 'level',
      );
    });

    test('an annotation with an error', () async {
      await expectField(
        "@Min('1') final int a;",
        problem: 'The annotation @Min on a has an error.',
        fix: 'Pass constant values of the types that it declares.',
      );
    });
  });
}
