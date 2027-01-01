/// Tells which generated code this version of the package can run.
///
/// Only generated code uses it. When a version of `wonzy_firebase_generator`
/// writes code for another runtime, this name does not exist there and the
/// code does not compile, instead of misbehaving. To fix that, use the same
/// minor version of both packages and run `build_runner` again.
const Object wonzyCodegenV1 = 'wonzy_firebase codegen 1';
