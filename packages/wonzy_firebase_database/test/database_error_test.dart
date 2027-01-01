import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_database/src/database_error_mapper.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

import 'support/database_stubs.dart';

void main() {
  // The names are in exception.dart of the platform interface 0.4.4+11, in
  // FlutterFirebaseDatabaseException.kt and in firebase_database_plugin.cpp.
  const codes = {
    'permission-denied': DatabaseErrorCode.permissionDenied,
    'expired-token': DatabaseErrorCode.unauthenticated,
    'invalid-token': DatabaseErrorCode.unauthenticated,
    'unavailable': DatabaseErrorCode.unavailable,
    'network-error': DatabaseErrorCode.unavailable,
    'disconnected': DatabaseErrorCode.disconnected,
    'data-stale': DatabaseErrorCode.aborted,
    'max-retries': DatabaseErrorCode.aborted,
    'overridden-by-set': DatabaseErrorCode.aborted,
    'conflicting-operation-in-progress': DatabaseErrorCode.aborted,
    'write-cancelled': DatabaseErrorCode.cancelled,
    'cancelled': DatabaseErrorCode.cancelled,
    'index-not-defined': DatabaseErrorCode.indexNotDefined,
    'deadline-exceeded': DatabaseErrorCode.timeout,
    'invalid-variant-type': DatabaseErrorCode.invalidArgument,
    'failure': DatabaseErrorCode.unknown,
    'user-code-exception': DatabaseErrorCode.unknown,
    'unknown': DatabaseErrorCode.unknown,
    'something-new': DatabaseErrorCode.unknown,
  };
  for (final MapEntry(key: name, value: code) in codes.entries) {
    test('$name of the SDK is ${code.name}', () {
      expect(databaseErrorCodeOf(name, 'Some text.'), code);
    });
  }

  const messages = {
    // Apple platforms, from a transaction.
    'maxretry': DatabaseErrorCode.aborted,
    'set': DatabaseErrorCode.aborted,
    'datastale': DatabaseErrorCode.aborted,
    'disconnect': DatabaseErrorCode.disconnected,
    'Client was disconnected while running a transaction':
        DatabaseErrorCode.disconnected,
    // Android, from a single read.
    'Index not defined, add ".indexOn": "n", for path "/a", to the rules':
        DatabaseErrorCode.indexNotDefined,
    'Permission denied': DatabaseErrorCode.permissionDenied,
    'Client is offline': DatabaseErrorCode.unavailable,
    // Apple platforms, from a single read.
    'Unable to get latest value for query /a, client offline with no active '
            'listeners and no matching disk cache entries':
        DatabaseErrorCode.unavailable,
    'Unable to get latest value for query /a: permission_denied':
        DatabaseErrorCode.permissionDenied,
    "Client doesn't have permission to access the desired data.":
        DatabaseErrorCode.permissionDenied,
    // Not the whole message, so not one of the short ones.
    'The offset is wrong': DatabaseErrorCode.unknown,
  };
  for (final MapEntry(key: message, value: code) in messages.entries) {
    test('an error without a code that says "$message" is ${code.name}', () {
      expect(databaseErrorCodeOf('unknown', message), code);
    });
  }

  test('a known code wins over the text', () {
    expect(
      databaseErrorCodeOf('write-cancelled', 'Permission denied'),
      DatabaseErrorCode.cancelled,
    );
  });

  test('an error of the SDK keeps its cause, message and stack', () {
    final cause = databaseException('permission-denied', message: 'No.');
    final error = toDatabaseError(cause, StackTrace.empty, path: 'a/b');
    expect(error.code, DatabaseErrorCode.permissionDenied);
    expect(error.message, 'No.');
    expect(error.path, 'a/b');
    expect(error.cause, same(cause));
    expect(error.stackTrace, StackTrace.empty);
    expect(error.isUnexpected, isFalse);
  });

  test('a raw error of the platform has a code too', () {
    final error = toDatabaseError(
      PlatformException(code: 'disconnected'),
      StackTrace.empty,
    );
    expect(error.code, DatabaseErrorCode.disconnected);
  });

  test('a timeout is not unexpected', () {
    final error = toDatabaseError(TimeoutException(null), StackTrace.empty);
    expect(error.code, DatabaseErrorCode.timeout);
    expect(error.isUnexpected, isFalse);
  });

  test('anything else is unknown and unexpected', () {
    final error = toDatabaseError(StateError('odd'), StackTrace.empty);
    expect(error.code, DatabaseErrorCode.unknown);
    expect(error.message, 'Bad state: odd');
    expect(error.isUnexpected, isTrue);
  });

  test('a message does not repeat the data that could not be parsed', () {
    expect(
      describe(const FormatException('No number', 'my secret')),
      'FormatException: No number',
    );
    expect(
      describe(ArgumentError.value('my secret', 'age', 'too low')),
      'ArgumentError: age: too low',
    );
    expect(describe(ArgumentError('too low')), 'ArgumentError: too low');
  });

  test('the text of an error names everything that is known', () {
    const error = DatabaseError(
      DatabaseErrorCode.abortedByCaller,
      message: 'm',
      path: 'a/b',
      reason: 'r',
    );
    expect(
      '$error',
      'DatabaseError(abortedByCaller, path: a/b, reason: r, message: m)',
    );
    expect('${const DatabaseAbort('full')}', 'DatabaseAbort(full)');
  });
}
