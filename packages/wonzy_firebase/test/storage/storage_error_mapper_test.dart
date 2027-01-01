import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/storage/storage_error.dart';
import 'package:wonzy_firebase/src/storage/storage_error_mapper.dart';

void main() {
  // Android, iOS and Windows: FlutterFirebaseStorageException.kt,
  // FLTFirebaseStoragePlugin.swift and firebase_storage_plugin.cpp in
  // firebase_storage 14.2.0. 'UNKNOWN' is what Android says for an exception
  // that does not come from Storage.
  const nativeCodes = {
    'object-not-found': StorageErrorCode.notFound,
    'bucket-not-found': StorageErrorCode.bucketNotFound,
    'project-not-found': StorageErrorCode.bucketNotFound,
    'quota-exceeded': StorageErrorCode.quotaExceeded,
    'unauthenticated': StorageErrorCode.unauthenticated,
    'unauthorized': StorageErrorCode.permissionDenied,
    'retry-limit-exceeded': StorageErrorCode.unavailable,
    'invalid-checksum': StorageErrorCode.corrupted,
    'download-size-exceeded': StorageErrorCode.tooLarge,
    'canceled': StorageErrorCode.cancelled,
    'unimplemented': StorageErrorCode.unsupportedPlatform,
    'unknown': StorageErrorCode.unknown,
    'UNKNOWN': StorageErrorCode.unknown,
  };
  // The Dart side of firebase_storage, src/firebase_storage.dart.
  const dartCodes = {'no-bucket': StorageErrorCode.bucketNotFound};
  // The web has the codes above and these. StorageErrorCode in
  // packages/storage/src/implementation/error.ts of firebase-js-sdk.
  const webCodes = {
    'unauthorized-app': StorageErrorCode.permissionDenied,
    'invalid-event-name': StorageErrorCode.invalidArgument,
    'invalid-url': StorageErrorCode.invalidArgument,
    'invalid-default-bucket': StorageErrorCode.bucketNotFound,
    'no-default-bucket': StorageErrorCode.bucketNotFound,
    'cannot-slice-blob': StorageErrorCode.unreadableFile,
    'server-file-wrong-size': StorageErrorCode.corrupted,
    'no-download-url': StorageErrorCode.unknown,
    'invalid-argument': StorageErrorCode.invalidArgument,
    'invalid-argument-count': StorageErrorCode.invalidArgument,
    'app-deleted': StorageErrorCode.unknown,
    'invalid-root-operation': StorageErrorCode.invalidArgument,
    'invalid-format': StorageErrorCode.invalidArgument,
    'internal-error': StorageErrorCode.unknown,
    'unsupported-environment': StorageErrorCode.unsupportedPlatform,
  };
  const sdkCodes = {...nativeCodes, ...dartCodes, ...webCodes};
  final stack = StackTrace.fromString('the original stack');

  for (final MapEntry(key: sdk, value: code) in sdkCodes.entries) {
    test('$sdk becomes ${code.name} and keeps the original', () {
      final exception = FirebaseException(
        plugin: 'firebase_storage',
        code: sdk,
        message: 'raw text',
      );

      final error = toStorageError(exception, stack);

      expect(error.code, code);
      expect(error.message, 'raw text');
      expect(error.cause, same(exception));
      expect(error.stackTrace, same(stack));
    });
  }

  // StorageError.swift of firebase-ios-sdk 12.18.0 to 13.3.0 writes the code of
  // NSURLError.h into this text. FLTFirebaseStoragePlugin.swift and
  // TaskStateChannelStreamHandler.swift pass it on with 'unknown'.
  group('iOS and macOS say in the text', () {
    StorageErrorCode codeOf(String message, {String code = 'unknown'}) =>
        toStorageError(
          FirebaseException(
            plugin: 'firebase_storage',
            code: code,
            message: message,
          ),
          stack,
        ).code;

    for (final code in [
      -1001,
      -1003,
      -1004,
      -1005,
      -1009,
      -1018,
      -1019,
      -1020,
    ]) {
      test('that there is no connection: $code', () {
        expect(
          codeOf('Unexpected $code code from backend'),
          StorageErrorCode.unavailable,
        );
      });
    }

    test('that something else is wrong', () {
      for (final message in [
        // A bad certificate, an answer of the server, and codes that only look
        // alike.
        'Unexpected -1202 code from backend',
        'Unexpected 503 code from backend',
        'Unexpected 1009 code from backend',
        'Unexpected -10090 code from backend',
        'Invalid data: Unexpected -1009 code from backend',
        'Unexpected -1009 code from backend, and more',
        '',
      ]) {
        expect(codeOf(message), StorageErrorCode.unknown, reason: message);
      }
    });

    test('nothing when the code is known', () {
      expect(
        codeOf('Unexpected -1009 code from backend', code: 'unauthorized'),
        StorageErrorCode.permissionDenied,
      );
    });

    test('nothing when there is no text', () {
      final error = toStorageError(
        FirebaseException(plugin: 'firebase_storage', code: 'unknown'),
        stack,
      );

      expect(error.code, StorageErrorCode.unknown);
    });
  });

  test('a code that no SDK has today becomes unknown', () {
    expect(storageErrorCodeOf('brand-new'), StorageErrorCode.unknown);
    expect(storageErrorCodeOf(''), StorageErrorCode.unknown);
  });

  test('the code of this package never comes out of the SDK mapping', () {
    const packageOnly = StorageErrorCode.contentTypeNotAllowed;
    final mapped = {
      for (final sdk in [...sdkCodes.keys, packageOnly.name])
        storageErrorCodeOf(sdk),
    };

    expect(
      mapped,
      StorageErrorCode.values.toSet().difference({packageOnly}),
      reason: 'every other code is reachable',
    );
  });

  test('an exception of the platform has the same codes', () {
    final exception = PlatformException(
      code: 'unauthorized',
      message: 'raw text',
    );

    final error = toStorageError(exception, stack);

    expect(error.code, StorageErrorCode.permissionDenied);
    expect(error.message, 'raw text');
    expect(error.cause, same(exception));
    expect(error.stackTrace, same(stack));
  });

  test('an ArgumentError becomes invalidArgument', () {
    final original = ArgumentError.value(0, 'value', 'not supported');

    final error = toStorageError(original, stack);

    expect(error.code, StorageErrorCode.invalidArgument);
    expect(error.message, contains('not supported'));
    expect(error.cause, same(original));
    expect(error.stackTrace, same(stack));
  });

  test('a bug becomes unknown and keeps the original', () {
    final original = StateError('odd');

    final error = toStorageError(original, stack);

    expect(error.code, StorageErrorCode.unknown);
    expect(error.message, contains('odd'));
    expect(error.cause, same(original));
    expect(error.stackTrace, same(stack));
  });

  test('an exception of another package becomes unknown without a trace', () {
    final error = toStorageError(const FormatException('odd'), stack);

    expect(error.code, StorageErrorCode.unknown);
    expect(error.message, contains('not from Firebase'));
    expect(error.message, isNot(contains('odd')));
    expect(error.cause, isNull);
    expect(error.stackTrace, same(stack));
  });

  test('a StorageError stays as it is', () {
    const original = StorageError(StorageErrorCode.tooLarge);

    expect(toStorageError(original, stack), same(original));
  });
}
