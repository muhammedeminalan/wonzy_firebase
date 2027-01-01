import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';
import 'package:wonzy_firebase_generator/src/analysis/package_reader.dart';
import 'package:wonzy_firebase_generator/src/rules/field_list.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_options.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_source.dart';
import 'package:wonzy_firebase_generator/src/rules/written_fields.dart';

/// How the `rules` command can end.
enum RulesExit {
  /// Every block in the file fits the models.
  upToDate(0),

  /// The file has no block.
  notUpToDate(1),

  /// The command line is wrong.
  usage(64),

  /// Something in a file is wrong, or a file cannot be used. Nothing was
  /// written.
  failed(65);

  const RulesExit(this.code);

  /// The exit code of the process.
  final int code;
}

/// Runs `dart run wonzy_firebase_generator:rules` with [arguments].
///
/// Paths are relative to [directory], and the models are those of the package
/// that contains it.
Future<RulesExit> runRules(
  List<String> arguments, {
  required String directory,
  required StringSink out,
  required StringSink err,
}) async {
  final RulesOptions? options;
  try {
    options = RulesOptions.parse(arguments);
  } on FormatException catch (error) {
    err.write('${error.message}\n\n$rulesUsage');
    return RulesExit.usage;
  }
  if (options == null) {
    out.write(rulesUsage);
    return RulesExit.upToDate;
  }
  try {
    return await _RulesCommand(options, directory, out, err).run();
  } on _Failure catch (failure) {
    err.writeln(failure.message);
  } on InvalidGenerationSource catch (error) {
    err.writeln(error);
  }
  return RulesExit.failed;
}

/// Ends the command with a message about something that only the user can
/// change.
final class _Failure implements Exception {
  const _Failure(this.message);

  final String message;
}

/// A collection that a block can be written for.
typedef _Collection = ({String model, Uri library, List<String> function});

/// Collections by the name of their block, which is that of their accessor.
///
/// It is a name in Dart, so it can be a part of one in Security Rules too. Only
/// the collections of two libraries can have the same.
typedef _Collections = Map<String, List<_Collection>>;

final class _RulesCommand {
  _RulesCommand(this._options, this._directory, this._out, this._err);

  final RulesOptions _options;
  final String _directory;
  final StringSink _out;
  final StringSink _err;

  Future<RulesExit> run() async {
    _read(); // Reports a mistake before the analysis, which takes seconds.
    final collections = await _collections();
    // Somebody may have saved the file since then.
    final source = _read();
    final outdated = <RulesBlock, List<String>>{};
    for (final block in source.blocks) {
      final function = _functionOf(block, collections);
      if (!block.contains(function)) outdated[block] = function;
    }
    if (outdated.isNotEmpty) {
      _write(source.replace(outdated));
      final names = outdated.keys.map((block) => block.name).join(', ');
      _out.writeln('Updated in ${_options.file}: $names.');
    } else if (source.blocks.isNotEmpty) {
      _out.writeln('${_options.file} is up to date.');
    }
    source.blocks.map((block) => block.name).forEach(collections.remove);
    _explainMissing(collections);
    return source.blocks.isEmpty ? RulesExit.notUpToDate : RulesExit.upToDate;
  }

  File get _file => File(p.join(_directory, _options.file));

  RulesSource _read() {
    try {
      return RulesSource.parse(_file.readAsBytesSync());
    } on FileSystemException catch (error) {
      throw _Failure('Cannot read ${_options.file}: ${_reasonOf(error)}.');
    } on FormatException catch (error) {
      throw _notChanged(error.message);
    }
  }

  void _write(List<int> bytes) {
    try {
      _file.writeAsBytesSync(bytes);
    } on FileSystemException catch (error) {
      throw _Failure('Cannot write ${_options.file}: ${_reasonOf(error)}.');
    }
  }

  _Failure _notChanged(String reason) =>
      _Failure('${_options.file} is not changed.\n$reason');

  Future<_Collections> _collections() async {
    final root = _packageRoot();
    final package = await readPackage(root);
    final collections = _Collections();
    for (final MapEntry(key: library, value: models)
        in package.collections.entries) {
      for (final model in models) {
        final collection = model.collection!;
        final name = collection.accessor;
        final fields = writtenFields(
          model,
          collection,
          renamed: _options.renamed,
        );
        (collections[name] ??= []).add((
          model: model.name,
          library: library,
          function: fieldListFunction(name, fields),
        ));
      }
    }
    if (collections.isEmpty) {
      throw _Failure(
        'There is no class with @FireCollection in ${p.join(root, 'lib')}.\n'
        'Run the command in the package that has your models.',
      );
    }
    if (_options.renamed.isEmpty) {
      for (final file in package.metaFields) {
        _err.writeln(
          '$file creates MetaFields. Pass every name that it changes, such as '
          '--meta-field=createdAt=created_at.',
        );
      }
    }
    return collections;
  }

  String _packageRoot() {
    final start = p.normalize(p.absolute(_directory));
    var root = start;
    while (!File(p.join(root, 'pubspec.yaml')).existsSync()) {
      final parent = p.dirname(root);
      if (parent == root) {
        throw _Failure('$start is not in a package: there is no pubspec.yaml.');
      }
      root = parent;
    }
    return root;
  }

  List<String> _functionOf(RulesBlock block, _Collections collections) {
    final RulesBlock(:name, :line) = block;
    final owners = collections[name];
    if (owners == null) {
      throw _notChanged(
        'Line $line: no collection has the accessor `$name`. Remove the block, '
        'or write another name in both markers: '
        '${collections.keys.join(', ')}.',
      );
    }
    if (owners.length > 1) {
      throw _notChanged('Line $line: ${_sameAccessor(name, owners)}');
    }
    return owners.single.function;
  }

  String _sameAccessor(String name, List<_Collection> owners) {
    final models = owners.map((owner) => '${owner.model} (${owner.library})');
    return 'the accessor `$name` belongs to ${models.join(' and to ')}. '
        'Set another `accessor:` in all but one of them.';
  }

  void _explainMissing(_Collections collections) {
    final blocks = {
      for (final MapEntry(key: name, value: owners) in collections.entries)
        if (owners.length == 1)
          name:
              '// wonzy:begin $name\n'
              '${owners.single.function.join('\n')}\n'
              '// wonzy:end $name\n',
    };
    if (blocks.isNotEmpty) {
      _out.write('''

${_options.file} has no block for ${blocks.keys.join(', ')}.
Paste what you need into `match /databases/{database}/documents`:

${blocks.values.join('\n')}
Then add it to the conditions for create and update, such as:

&& request.resource.data.keys().hasOnly(${blocks.keys.first}Fields())
''');
    }
    for (final MapEntry(key: name, value: owners) in collections.entries) {
      if (owners.length == 1) continue;
      _out.writeln('\nNo block is possible: ${_sameAccessor(name, owners)}');
    }
  }
}

String _reasonOf(FileSystemException error) =>
    error.osError?.message ?? error.message;
