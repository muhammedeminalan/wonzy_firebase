import 'package:meta/meta.dart';
import 'package:wonzy_firebase_messaging/src/messaging_error.dart';

/// Settings of a `WonzyMessaging`.
@immutable
final class MessagingConfig {
  /// Creates the settings.
  const MessagingConfig({
    this.timeout = const Duration(seconds: 15),
    this.webVapidKey,
    this.onUnexpectedError,
  });

  /// How long a call waits for an answer before it fails with
  /// [MessagingErrorCode.timeout]. Asking the user for the permission has no
  /// limit.
  final Duration timeout;

  /// The public key of the project for push messages on the web. It is not a
  /// secret.
  ///
  /// The Firebase console has it under Settings > General > Cloud Messaging >
  /// Web Push certificates. Without it, `getToken()` fails on the web with
  /// [MessagingErrorCode.misconfigured]. Other platforms do not need it.
  final String? webVapidKey;

  /// Called for every error with [MessagingError.isUnexpected], for example to
  /// send it to a crash reporting service. Whatever it throws is ignored.
  ///
  /// An error of a stream comes once for each of its listeners.
  final void Function(MessagingError error)? onUnexpectedError;
}

/// Throws an [ArgumentError] when [config] cannot work.
void checkMessagingConfig(MessagingConfig config) {
  if (config.timeout <= Duration.zero) {
    throw ArgumentError.value(config.timeout, 'timeout', 'must be positive');
  }
}
