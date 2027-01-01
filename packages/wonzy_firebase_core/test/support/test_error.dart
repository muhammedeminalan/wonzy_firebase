import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// The smallest [FireError], for tests of code that works with any error.
final class TestError implements FireError {
  const TestError(this.message);

  @override
  final String message;

  @override
  Object? get cause => null;

  @override
  StackTrace? get stackTrace => null;

  @override
  bool get isUnexpected => false;

  @override
  String toString() => 'TestError($message)';
}
