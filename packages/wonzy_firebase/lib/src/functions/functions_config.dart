import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/functions/functions_error.dart';

/// Settings of a `WonzyFunctions`.
@immutable
final class FunctionsConfig {
  /// Creates the settings.
  const FunctionsConfig({
    this.timeout = const Duration(seconds: 60),
    this.onUnexpectedError,
  });

  /// How long a call waits before it fails with
  /// [FunctionsErrorCode.deadlineExceeded], unless the function has a limit of
  /// its own.
  ///
  /// 60 seconds is also how long a function may run on the server when its
  /// options do not say otherwise. With less, the app can give up on something
  /// that still succeeds.
  ///
  /// The SDKs have a limit too, but it starts after they have renewed the id
  /// token and the App Check token. This one counts everything.
  final Duration timeout;

  /// Called for every error with [FunctionsError.isUnexpected], for example to
  /// send it to a crash reporting service. Whatever it throws is ignored.
  final void Function(FunctionsError error)? onUnexpectedError;
}

/// Throws an [ArgumentError] when [timeout] cannot work.
void checkFunctionsTimeout(Duration timeout) {
  // The Android SDK takes 0 milliseconds as "no limit".
  if (timeout < const Duration(milliseconds: 1)) {
    throw ArgumentError.value(timeout, 'timeout', 'must be positive');
  }
}
