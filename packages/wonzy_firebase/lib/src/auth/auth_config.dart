import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/auth/auth_error.dart';

/// Settings of a `WonzyAuth`.
@immutable
final class AuthConfig {
  /// Creates the settings.
  const AuthConfig({
    this.timeout = const Duration(seconds: 15),
    this.onUnexpectedError,
  });

  /// How long a call waits for the server before it fails with
  /// [AuthErrorCode.timeout].
  ///
  /// Calls that wait for the user have no limit, such as the ones that open the
  /// window of a provider.
  final Duration timeout;

  /// Called for every error with [AuthError.isUnexpected], for example to send
  /// it to a crash reporting service. Whatever it throws is ignored.
  final void Function(AuthError error)? onUnexpectedError;
}

/// Throws an [ArgumentError] when [config] cannot work.
void checkAuthConfig(AuthConfig config) {
  if (config.timeout <= Duration.zero) {
    throw ArgumentError.value(config.timeout, 'timeout', 'must be positive');
  }
}
