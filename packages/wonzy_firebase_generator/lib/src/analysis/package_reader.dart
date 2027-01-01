import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';
import 'package:wonzy_firebase_generator/src/analysis/meta_names_reader.dart';
import 'package:wonzy_firebase_generator/src/analysis/model_reader.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// What the `lib/` directory of a package contains.
final class PackageModels {
  PackageModels._(this.collections, this.metaNames);

  /// The models with `@FireCollection`, by the address of their library.
  ///
  /// Libraries come in the order of their paths and models in the order of
  /// their declaration.
  final Map<Uri, List<ModelSpec>> collections;

  /// The names that the package gives to meta fields at run time.
  final List<MetaName> metaNames;
}

/// Reads the package at [root].
///
/// It reads models as the builder does, so both agree on every name. Neither a
/// build nor generated code is needed, only the packages of `pub get`.
///
/// Throws an [InvalidGenerationSource] at the first model that cannot be
/// generated.
Future<PackageModels> readPackage(String root) async {
  final directory = p.normalize(p.absolute(root, 'lib'));
  if (!Directory(directory).existsSync()) return PackageModels._({}, []);
  final contexts = AnalysisContextCollection(includedPaths: [directory]);
  try {
    final session = contexts.contexts.first.currentSession;
    final libraries = <LibraryElement>{};
    final metaNames = <MetaName>[];
    for (final path in _dartFilesIn(directory)) {
      final file = session.getParsedUnit(path);
      if (file is! ParsedUnitResult) continue;
      // Only some files need an analysis, which takes much longer than reading.
      if (mayHaveMetaNames(file.unit)) {
        final resolved = await session.getResolvedUnit(path);
        if (resolved is ResolvedUnitResult) {
          metaNames.addAll(metaNamesIn(resolved));
        }
      }
      if (!_hasAnnotations(file)) continue;
      final unit = await session.getUnitElement(path);
      // Every other result is a part that belongs to no library.
      if (unit is UnitElementResult) libraries.add(unit.fragment.element);
    }
    return PackageModels._({
      for (final library in libraries)
        library.uri: [
          for (final model in readModels(library))
            if (model.collection != null) model,
        ],
    }, metaNames);
  } finally {
    await contexts.dispose();
  }
}

List<String> _dartFilesIn(String directory) => [
  for (final file in Directory(directory).listSync(recursive: true))
    if (file is File && p.extension(file.path) == '.dart') file.path,
]..sort();

/// Whether a declaration in [file] has an annotation.
///
/// Throws when the file has a syntax error, because then a field could be
/// missing in what the analyzer makes of it.
bool _hasAnnotations(ParsedUnitResult file) {
  final declarations = file.unit.declarations;
  if (declarations.every((declaration) => declaration.metadata.isEmpty)) {
    return false;
  }
  for (final diagnostic in file.diagnostics) {
    if (diagnostic.severity != Severity.error) continue;
    final place = file.lineInfo.getLocation(diagnostic.offset);
    throw InvalidGenerationSource(
      '${file.uri}:$place has a syntax error.\n${diagnostic.message}',
    );
  }
  return true;
}
