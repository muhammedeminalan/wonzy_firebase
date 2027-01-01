import 'dart:async';

import 'package:wonzy_firebase/src/auth/auth_config.dart';
import 'package:wonzy_firebase/src/auth/auth_error.dart';
import 'package:wonzy_firebase/src/auth/auth_error_mapper.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// Runs SDK calls and turns every outcome into a result.
///
/// Repeats nothing: a second sign-in counts against the limits of Firebase, and
/// a second registration would fail.
final class AuthGuard {
  /// Creates a guard with the timeout and the listener of a config.
  const AuthGuard(this._config);

  final AuthConfig _config;

  /// Runs a call that only waits for the server.
  ///
  /// Set [isSignedIn] for a call about the user of the session.
  Future<AuthResult<T>> run<T>(
    Future<T> Function() action, {
    bool isSignedIn = false,
  }) => runWithUser(
    () => action().timeout(_config.timeout),
    isSignedIn: isSignedIn,
  );

  /// Runs a call that waits for the user as well, so it has no time limit.
  Future<AuthResult<T>> runWithUser<T>(
    Future<T> Function() action, {
    bool isSignedIn = false,
  }) async {
    try {
      return FireSuccess(await action());
    } on Object catch (error, stackTrace) {
      return failure(error, stackTrace, isSignedIn: isSignedIn);
    }
  }

  /// Turns something that was thrown into a failure, and reports it when it is
  /// unexpected.
  AuthResult<T> failure<T>(
    Object error,
    StackTrace stackTrace, {
    bool isSignedIn = false,
  }) {
    final mapped = toAuthError(error, stackTrace, isSignedIn: isSignedIn);
    final listener = _config.onUnexpectedError;
    if (listener != null && mapped.isUnexpected) {
      // A zone, because the listener may be async and fail later.
      runZonedGuarded(() => listener(mapped), (_, _) {});
    }
    return FireFailure(mapped);
  }
}
