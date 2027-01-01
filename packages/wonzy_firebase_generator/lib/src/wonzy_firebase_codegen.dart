import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';
import 'package:wonzy_firebase_generator/src/analysis/model_reader.dart';
import 'package:wonzy_firebase_generator/src/emitters/collection_emitter.dart';
import 'package:wonzy_firebase_generator/src/emitters/converter_emitter.dart';
import 'package:wonzy_firebase_generator/src/emitters/field_emitter.dart';

/// Generates the code for every annotated class of a library.
///
/// source_gen skips a library without annotations, before it resolves the
/// library, only for a [GeneratorForAnnotation]. The type argument is unused:
/// this package cannot name the annotations, see ADR-0003.
final class WonzyFirebaseCodegen extends GeneratorForAnnotation<Never> {
  /// Creates the generator.
  const WonzyFirebaseCodegen();

  @override
  String generate(LibraryReader library, BuildStep buildStep) {
    final models = readModels(library.element);
    return [
      if (models.any((model) => model.usesDeprecated)) _deprecated,
      for (final model in models) ...[
        emitConverters(model),
        emitFields(model),
        if (model.collection case final collection?)
          emitCollection(model, collection),
      ],
    ].join('\n\n');
  }
}

/// Who deprecates a field still has to read it from old documents.
const _deprecated = '''
// Something in the models is deprecated, and old documents still have it.
// ignore_for_file: deprecated_member_use_from_same_package''';
