import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/remote_config.dart';
import 'package:wonzy_firebase/src/remote_config/remote_config_error_mapper.dart';

/// An error of the SDK for JavaScript, which has no type in Dart.
class _JsError {
  _JsError(this.code);

  final String code;

  @override
  String toString() =>
      'FirebaseError: Remote Config: Something failed (remoteconfig/$code).';
}

RemoteConfigError _map(Object error) =>
    toRemoteConfigError(error, StackTrace.current);

void main() {
  // FirebaseRemoteConfig.fetch lists them. `throttle` is the one of Windows for
  // every fetch that fails.
  const pluginCodes = {
    'network-error': RemoteConfigErrorCode.unavailable,
    'internal': RemoteConfigErrorCode.unavailable,
    'cancelled': RemoteConfigErrorCode.cancelled,
    'throttled': RemoteConfigErrorCode.tooManyRequests,
    'throttle': RemoteConfigErrorCode.unavailable,
    'forbidden': RemoteConfigErrorCode.permissionDenied,
    'remote-config-server-error': RemoteConfigErrorCode.serverError,
    'unknown': RemoteConfigErrorCode.unknown,
    'new-code': RemoteConfigErrorCode.unknown,
  };
  for (final MapEntry(key: code, value: expected) in pluginCodes.entries) {
    test('$code of the plugin becomes ${expected.name}', () {
      final cause = FirebaseException(
        plugin: 'firebase_remote_config',
        code: code,
        message: 'odd',
      );
      final stackTrace = StackTrace.fromString('the stack');

      final error = toRemoteConfigError(cause, stackTrace);

      expect(error.code, expected);
      expect(error.message, 'odd');
      expect(error.cause, same(cause));
      expect(error.stackTrace, same(stackTrace));
    });
  }

  // ErrorCode in packages/remote-config/src/errors.ts, 12.18 to 13.4.
  const jsCodes = {
    'fetch-client-network': RemoteConfigErrorCode.unavailable,
    'fetch-timeout': RemoteConfigErrorCode.timeout,
    'fetch-throttle': RemoteConfigErrorCode.tooManyRequests,
    'fetch-client-parse': RemoteConfigErrorCode.serverError,
    'fetch-status': RemoteConfigErrorCode.serverError,
    'stream-error': RemoteConfigErrorCode.updatesUnavailable,
    'realtime-unavailable': RemoteConfigErrorCode.updatesUnavailable,
    'update-message-invalid': RemoteConfigErrorCode.updatesUnavailable,
    'update-not-fetched': RemoteConfigErrorCode.updatesUnavailable,
    'indexed-db-unavailable': RemoteConfigErrorCode.unknown,
  };
  for (final MapEntry(key: code, value: expected) in jsCodes.entries) {
    test('$code of the web becomes ${expected.name}', () {
      final error = _map(_JsError(code));

      expect(error.code, expected);
      expect(error.message, contains(code));
    });
  }

  test('a limit of this package becomes timeout', () {
    expect(_map(TimeoutException('late')).code, RemoteConfigErrorCode.timeout);
  });

  test('an error of the live updates on Android has a code of its own', () {
    // FirebaseRemoteConfigPlugin.kt, onListen.
    final error = _map(
      PlatformException(code: 'firebase_remote_config', message: 'odd'),
    );

    expect(error.code, RemoteConfigErrorCode.updatesUnavailable);
    expect(error.message, 'odd');
  });

  test('anything else becomes unknown', () {
    expect(_map(StateError('odd')).code, RemoteConfigErrorCode.unknown);
  });

  group('isUnexpected', () {
    const unexpected = {
      RemoteConfigErrorCode.permissionDenied,
      RemoteConfigErrorCode.invalidValue,
      RemoteConfigErrorCode.unknown,
    };
    for (final code in RemoteConfigErrorCode.values) {
      test('is ${unexpected.contains(code)} for ${code.name}', () {
        expect(RemoteConfigError(code).isUnexpected, unexpected.contains(code));
      });
    }
  });

  test('toString shows what is known', () {
    const short = RemoteConfigError(RemoteConfigErrorCode.unavailable);
    const long = RemoteConfigError(
      RemoteConfigErrorCode.invalidValue,
      parameter: 'max_members',
      message: 'not a whole number',
    );

    expect('$short', 'RemoteConfigError(unavailable)');
    expect(
      '$long',
      'RemoteConfigError(invalidValue, parameter: max_members, '
          'message: not a whole number)',
    );
  });
}
