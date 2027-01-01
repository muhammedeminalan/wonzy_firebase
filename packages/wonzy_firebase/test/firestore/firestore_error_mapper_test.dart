import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error_mapper.dart';

void main() {
  // Every code of FlutterFirebaseFirestoreException.java in cloud_firestore
  // 7.3.0, which are the codes of gRPC, and two that the plugins for Apple
  // ('parse-error') and Windows ('unknown-error') add.
  const sdkCodes = {
    'aborted': FirestoreErrorCode.aborted,
    'already-exists': FirestoreErrorCode.alreadyExists,
    'cancelled': FirestoreErrorCode.cancelled,
    'data-loss': FirestoreErrorCode.unknown,
    'deadline-exceeded': FirestoreErrorCode.unavailable,
    'failed-precondition': FirestoreErrorCode.failedPrecondition,
    'internal': FirestoreErrorCode.unknown,
    'invalid-argument': FirestoreErrorCode.invalidArgument,
    'not-found': FirestoreErrorCode.notFound,
    'out-of-range': FirestoreErrorCode.unknown,
    'parse-error': FirestoreErrorCode.unknown,
    'permission-denied': FirestoreErrorCode.permissionDenied,
    'resource-exhausted': FirestoreErrorCode.resourceExhausted,
    'unauthenticated': FirestoreErrorCode.unauthenticated,
    'unavailable': FirestoreErrorCode.unavailable,
    'unimplemented': FirestoreErrorCode.unknown,
    'unknown': FirestoreErrorCode.unknown,
    'unknown-error': FirestoreErrorCode.unknown,
  };
  const packageOnly = {
    FirestoreErrorCode.timeout,
    FirestoreErrorCode.parse,
    FirestoreErrorCode.abortedByCaller,
  };
  final stack = StackTrace.fromString('the original stack');

  for (final MapEntry(key: sdk, value: code) in sdkCodes.entries) {
    test('$sdk becomes ${code.name} and keeps the original', () {
      final exception = FirebaseException(
        plugin: 'cloud_firestore',
        code: sdk,
        message: 'raw text',
      );

      final error = toFirestoreError(exception, stack);

      expect(error.code, code);
      expect(error.message, 'raw text');
      expect(error.cause, same(exception));
      expect(error.stackTrace, same(stack));
    });
  }

  test('a code that no SDK has today becomes unknown', () {
    expect(firestoreErrorCodeOf('brand-new'), FirestoreErrorCode.unknown);
    expect(firestoreErrorCodeOf(''), FirestoreErrorCode.unknown);
  });

  test('codes of this package never come out of the SDK mapping', () {
    final mapped = {
      for (final sdk in [
        ...sdkCodes.keys,
        'brand-new',
        for (final code in packageOnly) code.name,
        'aborted-by-caller',
      ])
        firestoreErrorCodeOf(sdk),
    };

    expect(mapped.intersection(packageOnly), isEmpty);
    expect(
      {...mapped, ...packageOnly},
      FirestoreErrorCode.values.toSet(),
      reason: 'every code is reachable',
    );
  });

  test('a TransactionAbort keeps the object of the caller', () {
    final reason = Object();
    final abort = TransactionAbort(reason);

    final error = toFirestoreError(abort, stack);

    expect(error.code, FirestoreErrorCode.abortedByCaller);
    expect(error.reason, same(reason));
    expect(error.cause, same(abort));
    expect(error.stackTrace, same(stack));
  });

  test('a TimeoutException becomes timeout', () {
    final exception = TimeoutException('too slow');

    final error = toFirestoreError(exception, stack);

    expect(error.code, FirestoreErrorCode.timeout);
    expect(error.message, 'too slow');
    expect(error.cause, same(exception));
    expect(error.stackTrace, same(stack));
  });

  test('a message does not have the value that caused it', () {
    const secret = 'jane@example.com';
    for (final (error, message) in [
      (() => DateTime.parse(secret), 'FormatException: Invalid date format'),
      (
        () => throw ArgumentError.value(secret, 'mail', 'is wrong'),
        'ArgumentError: mail: is wrong',
      ),
      (() => throw ArgumentError('is wrong'), 'ArgumentError: is wrong'),
      (() => throw StateError('is wrong'), 'Bad state: is wrong'),
    ]) {
      try {
        error();
        fail('Nothing was thrown.');
      } on Object catch (error, stackTrace) {
        final result = toFirestoreError(error, stackTrace);
        expect(result.message, message);
        expect(result.cause, same(error));
      }
    }
  });

  test('an ArgumentError becomes invalidArgument', () {
    final original = ArgumentError.value(Object(), 'value', 'not supported');

    final error = toFirestoreError(original, stack);

    expect(error.code, FirestoreErrorCode.invalidArgument);
    expect(error.message, contains('not supported'));
    expect(error.cause, same(original));
    expect(error.stackTrace, same(stack));
  });

  test('anything else becomes unknown and keeps the original', () {
    const exception = FormatException('odd');

    final error = toFirestoreError(exception, stack);

    expect(error.code, FirestoreErrorCode.unknown);
    expect(error.message, contains('odd'));
    expect(error.cause, same(exception));
    expect(error.stackTrace, same(stack));
  });

  test('a FirestoreError stays as it is', () {
    const original = FirestoreError(FirestoreErrorCode.parse);

    expect(toFirestoreError(original, stack), same(original));
  });
}
