import 'dart:async';

import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';
import 'package:wonzy_firebase_messaging/src/messaging_config.dart';
import 'package:wonzy_firebase_messaging/src/messaging_error.dart';
import 'package:wonzy_firebase_messaging/src/messaging_error_mapper.dart';

/// Runs SDK calls and turns every outcome into a result.
///
/// Repeats nothing: the native SDKs try again by themselves.
final class MessagingGuard {
  /// Creates a guard with the timeout and the listener of a config.
  const MessagingGuard(this._config);

  final MessagingConfig _config;

  /// Runs a call that does not wait for the user.
  Future<MessagingResult<T>> run<T>(Future<T> Function() action) =>
      runWithUser(() => action().timeout(_config.timeout));

  /// Runs a call that waits for the user as well, so it has no time limit.
  Future<MessagingResult<T>> runWithUser<T>(Future<T> Function() action) async {
    try {
      return FireSuccess(await action());
    } on Object catch (error, stackTrace) {
      return failure(error, stackTrace);
    }
  }

  /// Turns something that was thrown into a failure, and reports it when it is
  /// unexpected.
  MessagingResult<T> failure<T>(Object error, StackTrace stackTrace) {
    final mapped = toMessagingError(error, stackTrace);
    final listener = _config.onUnexpectedError;
    if (listener != null && mapped.isUnexpected) {
      // A zone, because the listener may be async and fail later.
      runZonedGuarded(() => listener(mapped), (_, _) {});
    }
    return FireFailure(mapped);
  }
}
