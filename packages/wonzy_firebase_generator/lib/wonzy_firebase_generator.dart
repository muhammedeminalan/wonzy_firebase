/// The entry point for `build_runner`.
///
/// Add this package to the `dev_dependencies` and run
/// `dart run build_runner build`. Nothing has to be imported from here.
library;

import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';
import 'package:wonzy_firebase_generator/src/wonzy_firebase_codegen.dart';

/// Creates the builder that `build.yaml` names.
Builder wonzyFirebaseBuilder(BuilderOptions options) =>
    SharedPartBuilder(const [WonzyFirebaseCodegen()], 'wonzy_firebase');
