import 'package:meta/meta.dart';

/// What every error tells, whatever the Firebase product.
///
/// Each product has its own subclass with an enum `code` to switch on. A minor
/// version can add members here, but only with a default.
@immutable
abstract base class FireError {
  /// Lets a product, or a test, define its error.
  const FireError();

  /// The raw text of the SDK. For logs only: it is not translated and may
  /// contain document paths.
  String? get message;

  /// The original exception, or `null` when the package detected the problem.
  Object? get cause;

  /// Where [cause] was thrown.
  StackTrace? get stackTrace;

  /// Whether this points to a bug or broken data instead of something that
  /// happens in normal use, such as being offline. Report these to your crash
  /// reporting.
  bool get isUnexpected;
}
