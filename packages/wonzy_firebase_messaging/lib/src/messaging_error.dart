import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// The outcome of a Messaging call.
typedef MessagingResult<T> = FireResult<T, MessagingError>;

/// Why a Messaging call failed.
///
/// A minor version can add values, so end a `switch` with `_`.
enum MessagingErrorCode {
  /// Apple has not given this device an address for push messages yet. Firebase
  /// needs it before it can do anything. Apple platforms only.
  ///
  /// Normal in the first seconds after the start and without a network:
  /// `watchToken()` has the token as soon as there is one. It stays like this
  ///
  /// - when the app lacks the Push Notifications capability,
  /// - on an iOS simulator older than iOS 16, or on a Mac that is neither
  ///   Apple silicon nor has a T2 chip,
  /// - when automatic initialization is off: call
  ///   `nativeMessaging.setAutoInitEnabled(true)` first.
  apnsTokenMissing,

  /// The user has not allowed notifications, and the browser gives no token
  /// without that. Web only: everywhere else a token needs no permission.
  permissionDenied,

  /// The server cannot be reached, or asks to slow down. Try again later.
  ///
  /// Android says so. Apple platforms and browsers often do not tell a missing
  /// network from other errors, and the code is [unknown].
  unavailable,

  /// There was no answer in time. Only this package returns it.
  ///
  /// That does not stop the call: a topic can still be subscribed later.
  timeout,

  /// The name of the topic is not allowed: 1 to 900 letters without accents,
  /// digits, and `-`, `_`, `.`, `~` or `%`.
  ///
  /// This is checked before the call, so nothing was sent.
  invalidTopic,

  /// The decoder of the app could not read the data of a message. Look at
  /// [MessagingError.cause]. Only this package returns it.
  parse,

  /// Something is missing in the Firebase console or in the setup of the app,
  /// for example the key for the web. [MessagingError.message] says what.
  misconfigured,

  /// There are no push messages here: a browser without them, an Android device
  /// without Google Play services, Windows or Linux. Also topics on the web.
  unsupportedPlatform,

  /// Any other error. Look at [MessagingError.message] and
  /// [MessagingError.cause].
  unknown,
}

/// A failed Messaging call, or an event that could not be read. Switch on
/// [code].
final class MessagingError implements FireError {
  /// Creates an error, for example to return a failure from a fake in a test.
  const MessagingError(this.code, {this.message, this.cause, this.stackTrace});

  /// What went wrong.
  final MessagingErrorCode code;

  @override
  final String? message;

  /// What was thrown, if anything.
  ///
  /// After [MessagingErrorCode.parse] it is what the decoder threw,
  /// and can hold a part of the message. Remove that before it leaves the
  /// device.
  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;

  @override
  bool get isUnexpected => switch (code) {
    MessagingErrorCode.invalidTopic ||
    MessagingErrorCode.parse ||
    MessagingErrorCode.misconfigured ||
    MessagingErrorCode.unknown => true,
    MessagingErrorCode.apnsTokenMissing ||
    MessagingErrorCode.permissionDenied ||
    MessagingErrorCode.unavailable ||
    MessagingErrorCode.timeout ||
    // Not a bug: the app runs on devices that its developer did not choose.
    MessagingErrorCode.unsupportedPlatform => false,
  };

  @override
  String toString() {
    final parts = [code.name, if (message != null) 'message: $message'];
    return 'MessagingError(${parts.join(', ')})';
  }
}
