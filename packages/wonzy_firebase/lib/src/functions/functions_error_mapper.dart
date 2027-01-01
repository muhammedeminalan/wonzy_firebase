import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:wonzy_firebase/src/functions/functions_error.dart';
import 'package:wonzy_firebase/src/functions/json_values.dart';

/// Turns anything that a call of [function] threw into a [FunctionsError].
FunctionsError toFunctionsError(
  Object error,
  StackTrace stackTrace, {
  required String function,
}) => switch (error) {
  TimeoutException(:final message) => FunctionsError(
    FunctionsErrorCode.deadlineExceeded,
    function: function,
    message: message,
    cause: error,
    stackTrace: stackTrace,
  ),
  FirebaseFunctionsException(:final message) => FunctionsError(
    _codeOf(error),
    function: function,
    message: message,
    details: withStringKeys(error.details as Object?),
    cause: error,
    stackTrace: stackTrace,
  ),
  _ => FunctionsError(
    FunctionsErrorCode.unknown,
    function: function,
    message: '$error',
    cause: error,
    stackTrace: stackTrace,
  ),
};

FunctionsErrorCode _codeOf(FirebaseFunctionsException error) {
  if (_hasNoSession(error)) return FunctionsErrorCode.unauthenticated;
  if (_hasNoAnswer(error)) return FunctionsErrorCode.unavailable;
  return functionsErrorCodeOf(error.code);
}

/// Whether the session of the user has ended.
///
/// Phones renew the id token before the call. An error of that is none of the
/// Functions SDK, so the plugin makes `unknown` of it. The web sends the call
/// without a token, and the function answers.
bool _hasNoSession(FirebaseFunctionsException error) =>
    error.code == 'unknown' &&
    error.details == null &&
    _endedSession.any((error.message ?? '').contains);

const _endedSession = [
  // Android has one exception for the four, and its name is in the message.
  'FirebaseAuthInvalidUserException',
  // AuthErrors.swift: disabled, not found, token expired, token invalid. The
  // texts are not translated.
  'The user account has been disabled',
  'There is no user record corresponding to this identifier',
  "The user's credential is no longer valid",
  "This user's credential isn't valid for this project",
];

/// Whether the device got no answer at all.
///
/// The SDKs have a code for that on Android only, and there not always:
///
/// - Apple: an error of the connection is none of the SDK, and the plugin makes
///   `unknown` of it. The message is in the language of the device.
/// - Android: the id token is renewed before the call. When that fails, the
///   plugin makes `unknown` of it as well, with the name of the exception.
/// - Web: `internal`, like a function that crashed. The message ends with the
///   HTTP status, which is 0 when there is none.
bool _hasNoAnswer(FirebaseFunctionsException error) {
  final message = error.message ?? '';
  return switch (error.code) {
    'unknown' =>
      message.contains('FirebaseNetworkException') ||
          (_isApple && error.details == null),
    'internal' => message.endsWith(' [0]'),
    _ => false,
  };
}

bool get _isApple =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// Translates `FirebaseFunctionsException.code`.
///
/// Never returns a code that only this package uses.
FunctionsErrorCode functionsErrorCodeOf(String code) => switch (code) {
  'cancelled' => FunctionsErrorCode.cancelled,
  'invalid-argument' => FunctionsErrorCode.invalidArgument,
  'deadline-exceeded' => FunctionsErrorCode.deadlineExceeded,
  'not-found' => FunctionsErrorCode.notFound,
  'already-exists' => FunctionsErrorCode.alreadyExists,
  'permission-denied' => FunctionsErrorCode.permissionDenied,
  'resource-exhausted' => FunctionsErrorCode.resourceExhausted,
  'failed-precondition' => FunctionsErrorCode.failedPrecondition,
  'aborted' => FunctionsErrorCode.aborted,
  'out-of-range' => FunctionsErrorCode.outOfRange,
  'unimplemented' => FunctionsErrorCode.unimplemented,
  'internal' => FunctionsErrorCode.internal,
  'unavailable' => FunctionsErrorCode.unavailable,
  'data-loss' => FunctionsErrorCode.dataLoss,
  'unauthenticated' => FunctionsErrorCode.unauthenticated,
  // 'unknown', and whatever a later SDK adds.
  _ => FunctionsErrorCode.unknown,
};
