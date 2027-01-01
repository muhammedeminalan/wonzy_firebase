import 'package:source_gen/source_gen.dart';
import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/analysis/package_reader.dart';

import '../support/app_package.dart';
import '../support/generated.dart';
import '../support/sources.dart';

String _collection(String name, String path) =>
    '''
@FireCollection('$path')
class $name {
  const $name(this.title);
  final String title;
}
''';

/// The collections of a package with [files], such as `package:app/club.dart
/// Club`.
Future<List<String>> _read(
  Map<String, String> files, {
  String path = '.',
}) async {
  final app = await createApp(files, path: path);
  final package = await readPackage(app.path);
  return [
    for (final MapEntry(key: uri, value: models) in package.collections.entries)
      for (final model in models) '$uri ${model.name}',
  ];
}

void main() {
  test('finds every collection in lib/, in the order of the files', () async {
    expect(
      await _read({
        'lib/src/z/club.dart': clubLibrary(
          "${_collection('Club', 'clubs')}${_collection('Archive', 'a')}",
        ),
        'lib/b.dart': clubLibrary(_collection('Member', 'members')),
        'lib/address.dart': clubLibrary('''
@FireModel()
class Address { const Address(this.city); final String city; }
'''),
        'lib/plain.dart': 'class Plain {}',
        'lib/README.md': "@FireCollection('no Dart')",
        'test/other.dart': clubLibrary(_collection('Other', 'others')),
      }),
      [
        'package:app/b.dart Member',
        'package:app/src/z/club.dart Club',
        'package:app/src/z/club.dart Archive',
      ],
    );
  });

  test('reads the same as the builder, also after a build', () async {
    final library = clubLibrary('''
@FireCollection('clubs', softDelete: true)
class Club {
  const Club(this.id, this.home, this.sport);
  final String id;
  @FireField(name: 'home_address')
  final Address home;
  final Sport sport;
}
@FireModel()
class Address { const Address(this.city); final String city; }
enum Sport { chess }
''');
    final outputs = await generate({clubPath: library});
    final app = await createApp({
      'lib/club.dart': library,
      'lib/club.g.dart': outputs['app|lib/club.g.dart']!,
    });

    final club = (await readPackage(app.path)).collections.values.single.single;
    expect(club.collection!.accessor, 'clubs');
    expect(club.collection!.softDelete, isTrue);
    expect(club.idField, 'id');
    expect(club.fields.map((field) => field.storedName), [
      'home_address',
      'sport',
    ]);
  });

  test('finds a model in a part, and ignores a part of nothing', () async {
    expect(
      await _read({
        'lib/models.dart': '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
part 'club.dart';
''',
        'lib/club.dart': "part of 'models.dart';\n${_collection('Club', 'c')}",
        'lib/old.dart': "part of 'gone.dart';\n${_collection('Old', 'old')}",
      }),
      ['package:app/models.dart Club'],
    );
  });

  test('works in a workspace, and with any analysis options', () async {
    expect(
      await _read(path: 'packages/app', {
        'analysis_options.yaml': 'analyzer: {exclude: [lib/models/**]}',
        'lib/models/analysis_options.yaml': 'linter: {rules: [avoid_print]}',
        'lib/models/club.dart': clubLibrary(_collection('Club', 'clubs')),
      }),
      ['package:app/models/club.dart Club'],
    );
  });

  test('finds the files that create MetaFields', () async {
    final app = await createApp({
      'lib/fire.dart': "const a = MetaFields(createdAt: 'created_at');",
      'lib/other.dart': 'class MyMetaFields {} // MetaFields',
    });

    expect((await readPackage(app.path)).metaFields, [
      Uri.parse('package:app/fire.dart'),
    ]);
  });

  test('a package without lib/ has no collections', () async {
    expect(await _read(const {}), isEmpty);
  });

  test('a model that cannot be generated is an error', () async {
    final app = await createApp({
      'lib/club.dart': clubLibrary('''
@FireCollection('clubs')
class Club { const Club(this.rules); final RegExp rules; }
'''),
    });

    await expectLater(
      readPackage(app.path),
      throwsA(
        isA<InvalidGenerationSource>().having(
          (error) => '$error',
          'text',
          allOf(
            startsWith('Club.rules has the unsupported type `RegExp`.\n'),
            contains('package:app/club.dart:7:'),
          ),
        ),
      ),
    );
  });

  test('a file with a syntax error is an error', () async {
    final app = await createApp({
      'lib/club.dart': clubLibrary(
        _collection('Club', 'clubs').replaceFirst('final String title;', '''
  final String title
  final int count;
'''),
      ),
    });

    await expectLater(
      readPackage(app.path),
      throwsA(
        isA<InvalidGenerationSource>().having(
          (error) => error.message,
          'message',
          'package:app/club.dart:9:18 has a syntax error.\n'
              "Expected to find ';'.",
        ),
      ),
    );
  });
}
