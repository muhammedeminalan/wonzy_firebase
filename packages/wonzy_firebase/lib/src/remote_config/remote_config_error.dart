import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// What a call about Remote Config returns.
typedef RemoteConfigResult<T> = FireResult<T, RemoteConfigError>;

/// Why something about Remote Config failed.
///
/// A minor version can add values, so end a `switch` with `_`.
enum RemoteConfigErrorCode {
  /// The server did not answer. Most of the time the device is offline.
  ///
  /// Android and Apple platforms use the same code for other failures before an
  /// answer, for example an API key that may not be used here. Windows has only
  /// this code for a fetch that failed, whatever the reason. When it never
  /// works, read [RemoteConfigError.message].
  unavailable,

  /// There was no answer within the time limit.
  timeout,

  /// The SDK makes a pause and does not ask the server, because of too many
  /// requests or because the server had trouble of its own. The pause gets
  /// longer each time, up to some hours.
  ///
  /// On the web a refresh waits during the pause, so it ends with this only
  /// after the whole time limit, or with [timeout] when that is shorter than
  /// two seconds. Windows says [unavailable] instead.
  tooManyRequests,

  /// The Remote Config API is turned off in the Google Cloud project, or the
  /// API key may not use it. The web says [serverError] instead.
  permissionDenied,

  /// The server answered with an error.
  serverError,

  /// Another fetch got in the way, for example the one of a live update. The
  /// values can be old. Apple platforms only.
  cancelled,

  /// The value in the console does not fit the type of the parameter, so the
  /// app uses the default. [RemoteConfigError.parameter] says which one.
  invalidValue,

  /// Live updates do not work at the moment. In general only the web says so,
  /// see `WonzyRemoteConfig.watchUpdates`.
  updatesUnavailable,

  /// The SDK has no live updates on this platform.
  unsupportedPlatform,

  /// Anything else.
  unknown,
}

/// A failure of Remote Config. Switch on [code].
final class RemoteConfigError implements FireError {
  /// Creates an error, for example to return a failure from a fake in a test.
  const RemoteConfigError(
    this.code, {
    this.parameter,
    this.message,
    this.cause,
    this.stackTrace,
  });

  /// What went wrong.
  final RemoteConfigErrorCode code;

  /// The name of the parameter, when the failure is about one.
  final String? parameter;

  /// What the SDK or this package says about it. For logs. For an invalid value
  /// it can contain a part of the value.
  @override
  final String? message;

  /// The original exception. For an invalid value it can contain the value.
  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;

  @override
  bool get isUnexpected => switch (code) {
    RemoteConfigErrorCode.permissionDenied ||
    RemoteConfigErrorCode.invalidValue ||
    RemoteConfigErrorCode.unknown => true,
    RemoteConfigErrorCode.unavailable ||
    RemoteConfigErrorCode.timeout ||
    RemoteConfigErrorCode.tooManyRequests ||
    RemoteConfigErrorCode.serverError ||
    RemoteConfigErrorCode.cancelled ||
    RemoteConfigErrorCode.updatesUnavailable ||
    RemoteConfigErrorCode.unsupportedPlatform => false,
  };

  @override
  String toString() {
    final parts = [
      code.name,
      if (parameter != null) 'parameter: $parameter',
      if (message != null) 'message: $message',
    ];
    return 'RemoteConfigError(${parts.join(', ')})';
  }
}
