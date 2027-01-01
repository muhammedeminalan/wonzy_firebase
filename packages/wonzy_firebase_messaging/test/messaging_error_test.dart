import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_messaging/src/messaging_error_mapper.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';

void main() {
  test('every code of the SDK has a code of this package', () {
    const codes = {
      MessagingErrorCode.apnsTokenMissing: ['apns-token-not-set'],
      MessagingErrorCode.permissionDenied: [
        'permission-blocked',
        'permission-default',
      ],
      MessagingErrorCode.unavailable: [
        'unavailable',
        'missing-device-id',
        'installations/app-offline',
      ],
      MessagingErrorCode.unsupportedPlatform: [
        'unsupported-browser',
        'indexed-db-unsupported',
      ],
      MessagingErrorCode.misconfigured: [
        'invalid-request',
        'failed-service-worker-registration',
        'invalid-vapid-key',
        'missing-app-config-values',
      ],
      MessagingErrorCode.unknown: ['unknown', 'token-subscribe-failed', ''],
    };

    for (final MapEntry(key: expected, value: names) in codes.entries) {
      for (final name in names) {
        expect(messagingErrorCodeOf(name, ''), expected, reason: name);
      }
    }
  });

  test('Android only has a text, and the text decides', () {
    const texts = {
      'java.util.concurrent.ExecutionException: java.io.IOException: '
              'SERVICE_NOT_AVAILABLE':
          MessagingErrorCode.unavailable,
      'java.io.IOException: INTERNAL_SERVER_ERROR':
          MessagingErrorCode.unavailable,
      'java.io.IOException: InternalServerError':
          MessagingErrorCode.unavailable,
      'java.io.IOException: TIMEOUT': MessagingErrorCode.unavailable,
      'java.io.IOException: TOO_MANY_REQUESTS': MessagingErrorCode.unavailable,
      'Firebase Installations Service is unavailable. Please try again later.':
          MessagingErrorCode.unavailable,
      'java.io.IOException: MISSING_INSTANCEID_SERVICE':
          MessagingErrorCode.unsupportedPlatform,
      'java.io.IOException: FIS_AUTH_ERROR': MessagingErrorCode.misconfigured,
      'java.io.IOException: API disabled. Please use another one.':
          MessagingErrorCode.misconfigured,
      'java.io.IOException: TOO_MANY_SUBSCRIBERS': MessagingErrorCode.unknown,
    };

    for (final MapEntry(key: text, value: expected) in texts.entries) {
      expect(messagingErrorCodeOf('unknown', text), expected, reason: text);
    }
  });

  test('keeps the message, the cause and the stack', () {
    final cause = FirebaseException(
      plugin: 'firebase_messaging',
      code: 'unavailable',
      message: 'No network.',
    );
    final stack = StackTrace.fromString('the original stack');

    final error = toMessagingError(cause, stack);

    expect(error.code, MessagingErrorCode.unavailable);
    expect(error.message, 'No network.');
    expect(error.cause, same(cause));
    expect(error.stackTrace, same(stack));
  });

  test('errors without a code of Firebase', () {
    final errors = <Object, MessagingErrorCode>{
      TimeoutException('late'): MessagingErrorCode.timeout,
      UnimplementedError('no topics'): MessagingErrorCode.unsupportedPlatform,
      MissingPluginException('no code'): MessagingErrorCode.unsupportedPlatform,
      StateError('odd'): MessagingErrorCode.unknown,
    };

    for (final MapEntry(key: thrown, value: expected) in errors.entries) {
      final error = toMessagingError(thrown, StackTrace.empty);
      expect(error.code, expected, reason: '$thrown');
      expect(error.cause, same(thrown));
    }
    expect(
      toMessagingError(StateError('odd'), StackTrace.empty).message,
      contains('odd'),
    );
  });

  test('an error of this package stays as it is', () {
    const error = MessagingError(MessagingErrorCode.invalidTopic);

    expect(toMessagingError(error, StackTrace.empty), same(error));
  });

  test('only what a developer has to fix is unexpected', () {
    final unexpected = [
      for (final code in MessagingErrorCode.values)
        if (MessagingError(code).isUnexpected) code,
    ];

    expect(unexpected, [
      MessagingErrorCode.invalidTopic,
      MessagingErrorCode.parse,
      MessagingErrorCode.misconfigured,
      MessagingErrorCode.unknown,
    ]);
  });

  test('its text has the code, and the message if there is one', () {
    expect(
      '${const MessagingError(MessagingErrorCode.timeout)}',
      'MessagingError(timeout)',
    );
    expect(
      '${const MessagingError(MessagingErrorCode.unknown, message: 'Odd.')}',
      'MessagingError(unknown, message: Odd.)',
    );
  });
}
