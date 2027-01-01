import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// The outcome of an Analytics call.
typedef AnalyticsResult<T> = FireResult<T, AnalyticsError>;

/// Why an Analytics call failed. Nothing was sent.
///
/// A minor version can add values, so end a `switch` with `_`.
enum AnalyticsErrorCode {
  /// A name is empty or too long, does not start with a letter, or has
  /// something else in it than letters, digits and `_`.
  invalidName,

  /// Firebase keeps this name for itself, or the prefix it starts with.
  reservedName,

  /// The event has more than 100 parameters, which is the limit of Analytics
  /// 360. Without 360 it is 25, and an event with more is sent without the
  /// others.
  tooManyParameters,

  /// A value is empty or too long, or it is neither a text nor a number.
  invalidValue,

  /// There is no Analytics on Windows. It works on Android, iOS, macOS and the
  /// web. On Linux not even `Firebase.initializeApp` works.
  unsupportedPlatform,

  /// Any other error. Look at [AnalyticsError.cause] and
  /// [AnalyticsError.stackTrace].
  unknown,
}

/// A failed Analytics call. Switch on [code].
///
/// This package puts no value into it that was logged, and no name that breaks
/// the rules: both can be made of data of a user. So it can go to a crash
/// reporting service as it is.
final class AnalyticsError implements FireError {
  /// Creates an error, for example to return a failure from a fake in a test.
  const AnalyticsError(this.code, {this.message, this.cause, this.stackTrace});

  /// What went wrong.
  final AnalyticsErrorCode code;

  /// What is wrong with which event, parameter or user property, in English and
  /// for a developer. For an error of the SDK, its raw text.
  @override
  final String? message;

  /// What the SDK threw, or `null` when this package found the problem.
  ///
  /// An exception that is not from Firebase is left out, because nobody knows
  /// what it holds.
  @override
  final Object? cause;

  /// Where the call failed. For a wrong event, this leads to the line that
  /// logged it.
  @override
  final StackTrace? stackTrace;

  /// True for everything but [AnalyticsErrorCode.unsupportedPlatform]: whoever
  /// is offline gets no error here, so each of them is a bug.
  @override
  bool get isUnexpected => code != AnalyticsErrorCode.unsupportedPlatform;

  @override
  String toString() {
    final parts = [code.name, if (message != null) 'message: $message'];
    return 'AnalyticsError(${parts.join(', ')})';
  }
}
