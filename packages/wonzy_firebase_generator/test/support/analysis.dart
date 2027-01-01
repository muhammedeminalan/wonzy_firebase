import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:source_gen/source_gen.dart';
import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/analysis/model_reader.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

import 'sources.dart';

/// The specs of the models in [declarations].
Future<List<ModelSpec>> specsOf(
  String declarations, {
  String imports = '',
  Map<String, String> others = const {},
}) =>
    specsOfLibrary(clubLibrary(declarations, imports: imports), others: others);

/// The specs of the models in [library], which has its own imports.
Future<List<ModelSpec>> specsOfLibrary(
  String library, {
  Map<String, String> others = const {},
}) => resolveSources({
  clubPath: library,
  ...others,
  ...runtimeSources,
}, (resolver) async => readModels(await resolver.libraryFor(_clubId)));

final _clubId = AssetId.parse(clubPath);

/// Expects that [declarations] are a build error at [element] with exactly
/// this message.
Future<void> expectInvalid(
  String declarations, {
  required String problem,
  required String fix,
  required String element,
  String imports = '',
  Map<String, String> others = const {},
}) => expectLater(
  specsOf(declarations, imports: imports, others: others),
  throwsInvalid(problem: problem, fix: fix, element: element),
);

/// Matches a build error with exactly this message at [element].
Matcher throwsInvalid({
  required String problem,
  required String fix,
  required String element,
}) => throwsA(
  isA<InvalidGenerationSource>()
      .having((error) => error.message, 'message', '$problem\n$fix')
      .having((error) => error.todo, 'todo', fix)
      .having((error) => error.element?.displayName, 'element', element)
      // The place in the source, which build_runner prints under the message.
      .having((error) => '$error', 'text', contains('^' * element.length)),
);

/// Writes [type] like Dart does, to compare a whole type at once.
String describe(TypeSpec type) {
  final name = switch (type) {
    ScalarTypeSpec(:final kind) => kind.name,
    EnumTypeSpec(:final code, :final hidesName) =>
      hidesName ? 'enum $code with a name' : 'enum $code',
    ListTypeSpec(:final item) => 'List<${describe(item)}>',
    SetTypeSpec(:final item) => 'Set<${describe(item)}>',
    MapTypeSpec(:final value) => 'Map<${describe(value)}>',
    ModelTypeSpec(:final code) => 'model $code',
  };
  return type.isNullable ? '$name?' : name;
}

/// Writes [argument] as in a constructor call, with what it stands for.
String describeArgument(ArgumentSpec argument) {
  final value = switch (argument) {
    IdArgument() => '<id>',
    FixedArgument(:final code) => code,
    FieldArgument(:final field, :final isNullable, :final defaultCode) =>
      '<${field.name}${isNullable ? '?' : ''}>'
          '${defaultCode == null ? '' : ' or $defaultCode'}',
  };
  final label = argument.label;
  return label == null ? value : '$label: $value';
}
