import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:wonzy_firebase_messaging/src/messaging_error.dart';

/// Turns anything that a Messaging call threw into a [MessagingError].
MessagingError toMessagingError(Object error, StackTrace stackTrace) {
  MessagingError as(MessagingErrorCode code, String? message) => MessagingError(
    code,
    message: message,
    cause: error,
    stackTrace: stackTrace,
  );

  return switch (error) {
    MessagingError() => error,
    TimeoutException(:final message) => as(MessagingErrorCode.timeout, message),
    FirebaseException(:final code, :final message) => as(
      messagingErrorCodeOf(code, message ?? ''),
      message,
    ),
    // What the SDK throws for topics on the web, and where it has no native
    // code. Covers UnimplementedError.
    UnsupportedError(:final message) ||
    MissingPluginException(
      :final message,
    ) => as(MessagingErrorCode.unsupportedPlatform, message),
    _ => as(MessagingErrorCode.unknown, '$error'),
  };
}

/// Translates `FirebaseException.code`.
///
/// Apple platforms: `NSDictionaryForNSError` in FLTFirebaseMessagingPlugin.m of
/// firebase_messaging. Web: packages/messaging/src/util/errors.ts in
/// firebase/firebase-js-sdk. Android has no codes, only the text of the
/// exception.
MessagingErrorCode messagingErrorCodeOf(String code, String message) =>
    switch (code) {
      'apns-token-not-set' => MessagingErrorCode.apnsTokenMissing,
      'permission-blocked' ||
      'permission-default' => MessagingErrorCode.permissionDenied,
      'unavailable' ||
      // No contact with the servers of Google since the app was installed.
      'missing-device-id' ||
      'installations/app-offline' => MessagingErrorCode.unavailable,
      'unsupported-browser' ||
      'indexed-db-unsupported' => MessagingErrorCode.unsupportedPlatform,
      // Apple: no sender id, or tokens are turned off in the Info.plist.
      'invalid-request' ||
      'failed-service-worker-registration' ||
      'invalid-vapid-key' ||
      'missing-app-config-values' => MessagingErrorCode.misconfigured,
      _ => _codeOfText(message),
    };

MessagingErrorCode _codeOfText(String message) {
  for (final MapEntry(key: code, value: texts) in _androidTexts.entries) {
    if (texts.any(message.contains)) return code;
  }
  return MessagingErrorCode.unknown;
}

/// What the exceptions of the Android libraries firebase-messaging,
/// firebase-installations and play-services-cloud-messaging say.
const Map<MessagingErrorCode, List<String>> _androidTexts = {
  MessagingErrorCode.unavailable: [
    'SERVICE_NOT_AVAILABLE',
    'INTERNAL_SERVER_ERROR',
    'InternalServerError',
    'TIMEOUT',
    'TOO_MANY_REQUESTS',
    'Please try again later',
  ],
  // No Google Play services.
  MessagingErrorCode.unsupportedPlatform: ['MISSING_INSTANCEID_SERVICE'],
  MessagingErrorCode.misconfigured: [
    // In most cases the API key is wrong, or restricted to other APIs.
    'FIS_AUTH_ERROR',
    // Tokens are turned off in the AndroidManifest.xml.
    'API disabled',
  ],
};
