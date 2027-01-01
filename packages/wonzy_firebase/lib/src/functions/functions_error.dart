import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// The outcome of a callable function.
typedef FunctionsResult<T> = FireResult<T, FunctionsError>;

/// Why a callable function failed.
///
/// Your function chooses most of these itself with `throw new HttpsError(...)`.
/// The comments say when Firebase or this package uses them.
///
/// A minor version can add values, so end a `switch` with `_`.
enum FunctionsErrorCode {
  /// The call was cancelled.
  cancelled,

  /// The request is wrong.
  ///
  /// This package returns it too, before anything is sent: when `encode` threw,
  /// or made something that JSON cannot hold. [FunctionsError.message] says
  /// what.
  ///
  /// It counts as a bug of the app, see [FunctionsError.isUnexpected]. When
  /// your function refuses what a user typed, [failedPrecondition] fits better.
  invalidArgument,

  /// There was no answer within the time limit.
  ///
  /// The function may still run, or may have done its work already. Look for
  /// the result before you call it again.
  deadlineExceeded,

  /// Something does not exist. On phones this can be the function itself: check
  /// its name and its region. On the web that is [unavailable].
  notFound,

  /// Something to create exists already.
  alreadyExists,

  /// The user may not do that. On phones also when Google Cloud does not let
  /// everybody call the function.
  permissionDenied,

  /// A quota is used up, yours or the one of Google Cloud.
  resourceExhausted,

  /// The function cannot do that now, for example because a club is full.
  failedPrecondition,

  /// The function lost against another change at the same time.
  aborted,

  /// A value is outside of what is allowed.
  outOfRange,

  /// The function does not support this call.
  unimplemented,

  /// The function crashed: it threw something else than an `HttpsError`. The
  /// log of the function says what.
  ///
  /// Do not send this code with details. On Apple platforms the SDK drops them,
  /// and the message as well.
  internal,

  /// No answer arrived. Most of the time the device is offline.
  ///
  /// The function may have run, when the connection broke after the request had
  /// left.
  ///
  /// The SDKs do not agree on a code for this. This package returns the same
  /// one everywhere, in place of `unknown` on Apple platforms and on Android
  /// when the session could not be renewed, and of `internal` on the web.
  ///
  /// So other things look the same: on the web a wrong name or region, and on
  /// Apple platforms a function that throws `unknown` without details, and
  /// whatever else goes wrong before the request leaves.
  unavailable,

  /// Data was lost for good.
  dataLoss,

  /// Nobody is signed in, or the session has ended, for example because the
  /// account is disabled or deleted. Also when the function enforces App Check,
  /// and App Check did not accept the app.
  ///
  /// The function answers that. But on phones the SDK renews the session before
  /// the call, and when that says that the session has ended, nothing is sent
  /// at all, even to a function that everybody may call.
  unauthenticated,

  /// Any other error. Look at [FunctionsError.cause].
  unknown,

  /// `decode` could not read the answer. The function did its work.
  ///
  /// Only this package returns it.
  parse,
}

/// A failed call of a function. Switch on [code].
final class FunctionsError extends FireError {
  /// Creates an error, for example to return a failure from a fake in a test.
  const FunctionsError(
    this.code, {
    this.function,
    this.message,
    this.details,
    this.cause,
    this.stackTrace,
  });

  /// What went wrong.
  final FunctionsErrorCode code;

  /// The name of the function, or its address without the query.
  final String? function;

  /// The text of the `HttpsError`, or the one of the SDK. For logs.
  ///
  /// It is not translated, and the web adds the HTTP status to it, such as
  /// ` [429]`. Choose the text for the user by [code] and [details].
  @override
  final String? message;

  /// The third argument of the `HttpsError`, or `null`.
  ///
  /// JSON: `null`, [bool], [num], [String], a [List], or a [Map] with [String]
  /// keys.
  final Object? details;

  /// The original exception. For logs only: it can hold data of the user.
  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;

  @override
  bool get isUnexpected => switch (code) {
    FunctionsErrorCode.invalidArgument ||
    FunctionsErrorCode.unimplemented ||
    FunctionsErrorCode.internal ||
    FunctionsErrorCode.dataLoss ||
    FunctionsErrorCode.unknown ||
    FunctionsErrorCode.parse => true,
    FunctionsErrorCode.cancelled ||
    FunctionsErrorCode.deadlineExceeded ||
    FunctionsErrorCode.notFound ||
    FunctionsErrorCode.alreadyExists ||
    FunctionsErrorCode.permissionDenied ||
    FunctionsErrorCode.resourceExhausted ||
    FunctionsErrorCode.failedPrecondition ||
    FunctionsErrorCode.aborted ||
    FunctionsErrorCode.outOfRange ||
    FunctionsErrorCode.unavailable ||
    FunctionsErrorCode.unauthenticated => false,
  };

  @override
  String toString() {
    final parts = [
      code.name,
      if (function != null) 'function: $function',
      if (message != null) 'message: $message',
    ];
    return 'FunctionsError(${parts.join(', ')})';
  }
}
