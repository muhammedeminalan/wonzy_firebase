import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';
import 'package:wonzy_firebase_generator/src/analysis/model_reader.dart';
import 'package:wonzy_firebase_generator/src/emitters/converter_emitter.dart';

/// Generates the code for every annotated class of a library.
///
/// source_gen skips a library without annotations, before it resolves the
/// library, only for a [GeneratorForAnnotation]. The type argument is unused:
/// this package cannot name the annotations, see ADR-0003.
final class WonzyFirebaseCodegen extends GeneratorForAnnotation<Never> {
  /// Creates the generator.
  const WonzyFirebaseCodegen();

  @override
  String generate(LibraryReader library, BuildStep buildStep) =>
      readModels(library.element).map(emitConverters).join('\n\n');
}
