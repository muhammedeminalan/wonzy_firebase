import 'dart:io';

import 'package:wonzy_firebase_generator/src/rules/rules_command.dart';

/// Writes the fields of the collections of an app into its Security Rules.
///
/// ```sh
/// dart run wonzy_firebase_generator:rules --file=firestore.rules
/// ```
Future<void> main(List<String> arguments) async {
  final exit = await runRules(
    arguments,
    directory: Directory.current.path,
    out: stdout,
    err: stderr,
  );
  exitCode = exit.code;
}
