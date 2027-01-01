import 'package:analyzer/dart/analysis/results.dart';
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:source_gen/builder.dart';
import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/wonzy_firebase_generator.dart';

import 'sources.dart';

/// Builds [sources] like `build_runner` and returns every `.g.dart` file.
Future<Map<String, String>> generate(Map<String, String> sources) async {
  final result = await testBuilders(
    [wonzyFirebaseBuilder(BuilderOptions.empty), combiningBuilder()],
    {...sources, ...runtimeSources},
    generateFor: sources.keys.toSet(),
    flattenOutput: true,
  );
  expect(result.errors, isEmpty);
  final testing = result.readerWriter.testing;
  return {
    for (final id in testing.assets)
      if (id.path.endsWith('.g.dart')) '$id': testing.readString(id),
  };
}

/// Builds the library [declarations] and returns its `.g.dart` file.
Future<String?> generateClub(String declarations) async {
  final outputs = await generate({clubPath: clubLibrary(declarations)});
  return outputs['app|lib/club.g.dart'];
}

/// What the analyzer finds in [sources] and in the code generated for them.
Future<List<String>> problemsOf(Map<String, String> sources) async {
  final outputs = await generate(sources);
  expect(outputs, isNotEmpty);
  return resolveSources({...sources, ...outputs, ...runtimeSources}, (
    resolver,
  ) async {
    final problems = <String>[];
    for (final path in sources.keys) {
      final library = await resolver.libraryFor(AssetId.parse(path));
      final result = await library.session.getResolvedLibraryByElement(library);
      for (final unit in (result as ResolvedLibraryResult).units) {
        for (final diagnostic in unit.diagnostics) {
          // Not every model needs each import of `clubLibrary`.
          if (diagnostic.message.startsWith('Unused import')) continue;
          problems.add('${unit.uri}: ${diagnostic.message}');
        }
      }
    }
    return problems;
  });
}
