/// What every error of this package tells, whatever the Firebase product.
///
/// Each product has its own implementation with an enum `code` to switch on.
abstract interface class FireError {
  /// The raw text of the SDK. For logs only: it is not translated and may
  /// contain document paths.
  String? get message;

  /// The original exception, or `null` when this package detected the problem.
  Object? get cause;

  /// Where [cause] was thrown.
  StackTrace? get stackTrace;

  /// Whether this points to a bug or broken data instead of something that
  /// happens in normal use, such as being offline. Report these to your crash
  /// reporting.
  bool get isUnexpected;
}
