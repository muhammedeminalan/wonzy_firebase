import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/auth/auth_error.dart';
import 'package:wonzy_firebase/src/core/fire_clock.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// Makes somebody who types wrong passwords wait.
///
/// Counts for each address, when signing in with a password and when proving
/// again who is there with one. Registering and other ways to sign in stay
/// open. Wrong passwords do not add up when [lockout] goes by between them:
/// somebody who waits that long needs no brake.
///
/// This is a brake in the app and not security. It lives in the memory of this
/// device: a restart, another device or a changed clock gets around it, and a
/// script that talks to Firebase never meets it. What protects the accounts is
/// Firebase itself, which answers with [AuthErrorCode.tooManyRequests]. The
/// brake helps a user to stop before that happens, because Firebase does not
/// say how long it blocks.
///
/// It counts answers, so it does not hold back calls that run at the same time.
/// Disable the button while one runs.
@immutable
final class SignInThrottle {
  /// Creates the settings.
  const SignInThrottle({
    this.maxFailures = 5,
    this.lockout = const Duration(seconds: 30),
    this.clock = systemClock,
  });

  /// How many wrong passwords in a row an address has before it is locked.
  final int maxFailures;

  /// How long an address is locked after the last wrong password, and how long
  /// a wrong password counts. The count starts again after that.
  final Duration lockout;

  /// Tells the time. Replace it to test the lock.
  final FireClock clock;
}

/// Counts wrong passwords, for each address.
final class SignInLock {
  /// Creates a lock that counts nothing when [_settings] is `null`.
  SignInLock(this._settings);

  final SignInThrottle? _settings;
  final _attempts = <String, ({int failures, DateTime countUntil})>{};

  /// Runs [check], a call that sends the password of [email] to the server.
  /// Fails with [AuthErrorCode.lockedOut] instead while the address is locked.
  Future<AuthResult<T>> guard<T>(
    String email,
    Future<AuthResult<T>> Function() check,
  ) async {
    final settings = _settings;
    if (settings == null) return check();
    // The server does not care about the case either.
    final key = email.trim().toLowerCase();
    if (_timeLeft(key, settings) case final left?) {
      return FireFailure(
        AuthError(
          AuthErrorCode.lockedOut,
          message: 'Too many wrong passwords on this device.',
          retryAfter: left,
        ),
      );
    }
    final result = await check();
    switch (result.errorOrNull?.code) {
      case AuthErrorCode.invalidCredentials:
        _count(key, settings);
      // With secondFactorRequired, the password was right.
      case null || AuthErrorCode.secondFactorRequired:
        _attempts.remove(key);
      case _:
        break;
    }
    return result;
  }

  Duration? _timeLeft(String key, SignInThrottle settings) {
    final attempts = _attempts[key];
    if (attempts == null) return null;
    final left = attempts.countUntil.difference(settings.clock());
    // More than the whole time is left when somebody has set the clock back.
    if (left <= Duration.zero || left > settings.lockout) {
      _attempts.remove(key);
      return null;
    }
    return attempts.failures < settings.maxFailures ? null : left;
  }

  void _count(String key, SignInThrottle settings) {
    final failures = _attempts[key]?.failures ?? 0;
    // Calls that ran at the same time do not make the lock longer.
    if (failures >= settings.maxFailures) return;
    _attempts[key] = (
      failures: failures + 1,
      countUntil: settings.clock().add(settings.lockout),
    );
  }
}
