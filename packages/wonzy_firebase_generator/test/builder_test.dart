import 'dart:io';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/wonzy_firebase_generator.dart';

import 'support/sources.dart';

Future<TestBuilderResult> _build(String library) => testBuilder(
  wonzyFirebaseBuilder(BuilderOptions.empty),
  {clubPath: library, ...runtimeSources},
  generateFor: {clubPath},
);

void main() {
  test('a model that cannot be generated fails the build', () async {
    final result = await _build(
      clubLibrary('''
@FireCollection('clubs')
class Club {
  const Club(this.rules);
  final RegExp rules;
}
'''),
    );

    expect(result.succeeded, isFalse);
    expect(
      result.errors.single,
      allOf(
        contains(
          'Club.rules has the unsupported type `RegExp`.\n'
          'Use a supported type, or exclude the field with '
          '@FireField(ignore: true).\n',
        ),
        contains('package:app/club.dart:9:16'),
        contains('final RegExp rules;'),
      ),
    );
  });

  test('build.yaml describes the builder', () {
    final builder = wonzyFirebaseBuilder(BuilderOptions.empty);
    final config = File('build.yaml').readAsStringSync();

    expect(builder.buildExtensions, {
      '.dart': ['.wonzy_firebase.g.part'],
    });
    expect(config, contains('builder_factories: ["wonzyFirebaseBuilder"]'));
    expect(
      config,
      contains('build_extensions: {".dart": [".wonzy_firebase.g.part"]}'),
    );
  });

  test('a library without models has no output', () async {
    final result = await _build(clubLibrary('class Club {}'));

    expect(result.succeeded, isTrue);
    expect(result.outputs, isEmpty);
  });
}
