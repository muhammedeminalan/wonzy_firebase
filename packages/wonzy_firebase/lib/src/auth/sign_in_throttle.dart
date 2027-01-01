import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/auth/auth_error.dart';
import 'package:wonzy_firebase/src/core/fire_result.dart';

/// Makes somebody who types wrong passwords wait.
///
/// Counts for each address, when signing in with a password and when proving
/// again who is there. Registering and other ways to sign in stay open.
///
/// This is a brake in the app and not security. It lives in the memory of this
/// device: a restart, another device or a changed clock gets around it, and a
/// script that talks to Firebase never meets it. What protects the accounts is
/// Firebase itself, which answers with [AuthErrorCode.tooManyRequests]. The
/// brake helps a user to stop before that happens, because Firebase does not
/// say how long it blocks.
@immutable
final class SignInThrottle {
  /// Creates the settings. Pass `DateTime.now` as [now], and a clock that you
  /// can move in a test.
  const SignInThrottle({
    required this.now,
    this.maxFailures = 5,
    this.lockout = const Duration(seconds: 30),
  });

  /// Tells the time.
  final DateTime Function() now;

  /// How many wrong passwords in a row an address has before it is locked.
  final int maxFailures;

  /// How long an address is locked. The count starts again after that.
  final Duration lockout;
}

/// Counts wrong passwords, for each address.
final class SignInLock {
  /// Creates a lock that counts nothing when [_settings] is `null`.
  SignInLock(this._settings);

  final SignInThrottle? _settings;
  final _attempts = <String, _Attempts>{};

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
    final lockedUntil = _attempts[key]?.lockedUntil;
    if (lockedUntil == null) return null;
    final left = lockedUntil.difference(settings.now());
    // More than the whole time is left when somebody has set the clock back.
    if (left > Duration.zero && left <= settings.lockout) return left;
    _attempts.remove(key);
    return null;
  }

  void _count(String key, SignInThrottle settings) {
    final attempts = _attempts.putIfAbsent(key, _Attempts.new);
    // Calls that ran at the same time do not make the lock longer.
    if (attempts.lockedUntil != null) return;
    attempts.failures++;
    if (attempts.failures < settings.maxFailures) return;
    attempts.lockedUntil = settings.now().add(settings.lockout);
  }
}

final class _Attempts {
  int failures = 0;
  DateTime? lockedUntil;
}
