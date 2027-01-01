import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/remote_config/remote_config_error.dart';

/// Settings of a `WonzyRemoteConfig`.
@immutable
final class RemoteConfigOptions {
  /// Creates the settings.
  const RemoteConfigOptions({
    this.timeout = const Duration(seconds: 15),
    this.minimumFetchInterval = const Duration(hours: 12),
    this.onUnexpectedError,
  });

  /// How long a refresh waits for the server before it fails with
  /// [RemoteConfigErrorCode.timeout]. At least one second.
  ///
  /// Apps wait for a refresh when they start, so this is shorter than the 60
  /// seconds of the SDKs. Their limit also begins later, after they have got an
  /// id for the installation. This one counts everything.
  final Duration timeout;

  /// How old the values of the last fetch may be. A refresh does not ask the
  /// server while they are younger, and succeeds with them.
  ///
  /// 12 hours is the value of Firebase. With a much shorter one in a published
  /// app, the server can answer [RemoteConfigErrorCode.tooManyRequests]. Use
  /// [Duration.zero] while you develop. Live updates do not wait for it.
  final Duration minimumFetchInterval;

  /// Called for every error with [RemoteConfigError.isUnexpected], for example
  /// to send it to a crash reporting service. Whatever it throws is ignored.
  ///
  /// This is the only way to hear of a value with the wrong type.
  final void Function(RemoteConfigError error)? onUnexpectedError;
}

/// The limit that the SDK gets for [timeout], the one of the whole refresh.
///
/// The web waits during a pause, and says only at the end of its limit that
/// this was the reason. So its limit has to end first.
Duration sdkTimeoutOf(Duration timeout, {required bool isWeb}) =>
    isWeb && timeout >= const Duration(seconds: 2)
    ? timeout - const Duration(seconds: 1)
    : timeout;

/// Throws an [ArgumentError] when [options] cannot work.
void checkRemoteConfigOptions(RemoteConfigOptions options) {
  // The SDKs count whole seconds, and take 0 as 60.
  if (options.timeout < const Duration(seconds: 1)) {
    throw ArgumentError.value(
      options.timeout,
      'timeout',
      'must be at least one second',
    );
  }
  if (options.minimumFetchInterval.isNegative) {
    throw ArgumentError.value(
      options.minimumFetchInterval,
      'minimumFetchInterval',
      'must not be negative',
    );
  }
}
