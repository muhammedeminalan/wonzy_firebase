import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:wonzy_firebase/src/remote_config/remote_config_error.dart';

/// Turns anything that the SDK threw into a [RemoteConfigError].
RemoteConfigError toRemoteConfigError(Object error, StackTrace stackTrace) {
  final (code, message) = switch (error) {
    TimeoutException(:final message) => (
      RemoteConfigErrorCode.timeout,
      message,
    ),
    FirebaseException(:final code, :final message) => (
      remoteConfigErrorCodeOf(code),
      message,
    ),
    // Every other call makes a FirebaseException of it. The stream of the live
    // updates passes it on, and its code is only the name of the plugin. It
    // rarely arrives: Android sends it from a thread where Flutter refuses it.
    PlatformException(:final message) => (
      RemoteConfigErrorCode.updatesUnavailable,
      message,
    ),
    // On the web most errors are the ones of the SDK for JavaScript. They end
    // with "(remoteconfig/fetch-timeout).", and have no type in Dart.
    _ => (
      remoteConfigErrorCodeOf(
        RegExp(r'\(remoteconfig/([a-z-]+)\)').firstMatch('$error')?[1],
      ),
      '$error',
    ),
  };
  return RemoteConfigError(
    code,
    message: message,
    cause: error,
    stackTrace: stackTrace,
  );
}

/// Translates the code of an SDK.
///
/// Never returns a code that only this package uses.
RemoteConfigErrorCode remoteConfigErrorCodeOf(String? code) => switch (code) {
  // Android and Apple platforms have `internal` for a request without an
  // answer. The plugin makes `network-error` of it when it knows the text, but
  // not the one of Android, and none on an iPhone in another language.
  //
  // Windows has `throttle` for every fetch that fails. The plugin reads the
  // number 1 as "throttled", but the SDK means "failed" (kFutureStatusFailure).
  'network-error' ||
  'internal' ||
  'throttle' ||
  'fetch-client-network' => RemoteConfigErrorCode.unavailable,
  'fetch-timeout' => RemoteConfigErrorCode.timeout,
  'throttled' || 'fetch-throttle' => RemoteConfigErrorCode.tooManyRequests,
  'forbidden' => RemoteConfigErrorCode.permissionDenied,
  'remote-config-server-error' ||
  'fetch-status' ||
  'fetch-client-parse' => RemoteConfigErrorCode.serverError,
  'cancelled' => RemoteConfigErrorCode.cancelled,
  'stream-error' ||
  'realtime-unavailable' ||
  'update-message-invalid' ||
  'update-not-fetched' => RemoteConfigErrorCode.updatesUnavailable,
  _ => RemoteConfigErrorCode.unknown,
};
