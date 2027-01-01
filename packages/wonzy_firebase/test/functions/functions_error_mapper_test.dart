import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/functions.dart';
import 'package:wonzy_firebase/src/functions/functions_error_mapper.dart';

import '../support/functions_stubs.dart';

FunctionsError _map(Object error) =>
    toFunctionsError(error, StackTrace.current, function: 'joinClub');

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  // The list of FirebaseFunctionsException.code.
  const codes = {
    'cancelled': FunctionsErrorCode.cancelled,
    'unknown': FunctionsErrorCode.unknown,
    'invalid-argument': FunctionsErrorCode.invalidArgument,
    'deadline-exceeded': FunctionsErrorCode.deadlineExceeded,
    'not-found': FunctionsErrorCode.notFound,
    'already-exists': FunctionsErrorCode.alreadyExists,
    'permission-denied': FunctionsErrorCode.permissionDenied,
    'resource-exhausted': FunctionsErrorCode.resourceExhausted,
    'failed-precondition': FunctionsErrorCode.failedPrecondition,
    'aborted': FunctionsErrorCode.aborted,
    'out-of-range': FunctionsErrorCode.outOfRange,
    'unimplemented': FunctionsErrorCode.unimplemented,
    'internal': FunctionsErrorCode.internal,
    'unavailable': FunctionsErrorCode.unavailable,
    'data-loss': FunctionsErrorCode.dataLoss,
    'unauthenticated': FunctionsErrorCode.unauthenticated,
  };

  for (final MapEntry(key: code, value: expected) in codes.entries) {
    test('$code becomes ${expected.name}', () {
      expect(_map(StubFunctionsException(code)).code, expected);
    });
  }

  test('every code has one of the SDK, but the one of this package', () {
    expect({
      ...codes.values,
      FunctionsErrorCode.parse,
    }, FunctionsErrorCode.values.toSet());
  });

  test('a code of a later SDK becomes unknown', () {
    final error = StubFunctionsException('new-code');

    expect(_map(error).code, FunctionsErrorCode.unknown);
  });

  test('keeps what the function sent', () {
    final cause = StubFunctionsException(
      'failed-precondition',
      message: 'The club is full.',
      // The codec of the plugin makes maps without types.
      details: const <Object?, Object?>{
        'limit': <Object?, Object?>{'members': 30},
      },
    );
    final stackTrace = StackTrace.fromString('the stack');

    final error = toFunctionsError(cause, stackTrace, function: 'joinClub');

    expect(error.code, FunctionsErrorCode.failedPrecondition);
    expect(error.function, 'joinClub');
    expect(error.message, 'The club is full.');
    final details = error.details! as Map<String, Object?>;
    expect(details['limit'], isA<Map<String, Object?>>());
    expect(details, {
      'limit': {'members': 30},
    });
    expect(error.cause, same(cause));
    expect(error.stackTrace, same(stackTrace));
  });

  test('a limit that this package set is the one of the SDK', () {
    final error = _map(TimeoutException('late'));

    expect(error.code, FunctionsErrorCode.deadlineExceeded);
    expect(error.function, 'joinClub');
    expect(error.message, 'late');
  });

  test('anything else becomes unknown', () {
    final cause = PlatformException(code: 'odd');
    final error = _map(cause);

    expect(error.code, FunctionsErrorCode.unknown);
    expect(error.function, 'joinClub');
    expect(error.message, contains('odd'));
    expect(error.cause, same(cause));
  });

  group('a session that has ended is unauthenticated', () {
    // kErrorUserDisabled, kErrorUserNotFound, kErrorUserTokenExpired and
    // kErrorInvalidUserToken in AuthErrors.swift, 12.18 to 13.3.
    const messages = [
      'The user account has been disabled by an administrator.',
      'There is no user record corresponding to this identifier.',
      "The user's credential is no longer valid. The user must sign in again.",
      "This user's credential isn't valid for this project.",
    ];

    test('on Apple platforms', () {
      for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
        debugDefaultTargetPlatformOverride = platform;
        for (final message in messages) {
          final error = StubFunctionsException('unknown', message: message);
          expect(
            _map(error).code,
            FunctionsErrorCode.unauthenticated,
            reason: message,
          );
        }
      }
    });

    test('on Android', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final error = StubFunctionsException(
        'unknown',
        message:
            'com.google.firebase.auth.FirebaseAuthInvalidUserException: odd',
      );

      expect(_map(error).code, FunctionsErrorCode.unauthenticated);
    });

    test('but not when the function says it with a code of its own', () {
      final coded = StubFunctionsException('not-found', message: messages[1]);
      final detailed = StubFunctionsException(
        'unknown',
        message: messages[1],
        details: 1,
      );

      expect(_map(coded).code, FunctionsErrorCode.notFound);
      expect(_map(detailed).code, FunctionsErrorCode.unknown);
    });
  });

  group('no answer is unavailable', () {
    // FirebaseFunctionsPlugin.swift, createFlutterError: an NSURLError is not
    // of the domain com.firebase.functions.
    final offline = StubFunctionsException(
      'unknown',
      message: 'İnternet bağlantısı çevrimdışı görünüyor.',
    );

    test('on Apple platforms, where it has no code', () {
      for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
        debugDefaultTargetPlatformOverride = platform;
        expect(_map(offline).code, FunctionsErrorCode.unavailable);
      }
    });

    test('but not when a function on Apple platforms sent details', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final error = StubFunctionsException('unknown', details: 1);

      expect(_map(error).code, FunctionsErrorCode.unknown);
    });

    test('on Android, when the id token cannot be renewed', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      // FlutterFirebaseFunctionsPlugin.kt, getExceptionDetails: the message of
      // the ExecutionException around it.
      final error = StubFunctionsException(
        'unknown',
        message:
            'com.google.firebase.FirebaseNetworkException: A network error '
            '(such as timeout, interrupted connection or unreachable host) has '
            'occurred.',
      );

      expect(_map(error).code, FunctionsErrorCode.unavailable);
      expect(_map(offline).code, FunctionsErrorCode.unknown);
    });

    test('on the web, where the HTTP status is 0', () {
      // _errorForResponse in the Functions SDK for JavaScript, 12.18 to 13.4.
      final offline = StubFunctionsException(
        'internal',
        message: 'internal [0]',
      );
      expect(_map(offline).code, FunctionsErrorCode.unavailable);
      for (final message in ['INTERNAL [500]', 'Row [0] is bad. [500]']) {
        final crash = StubFunctionsException('internal', message: message);
        expect(_map(crash).code, FunctionsErrorCode.internal, reason: message);
      }
    });
  });
}
