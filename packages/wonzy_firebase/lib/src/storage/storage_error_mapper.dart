import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/services.dart';
import 'package:wonzy_firebase/src/storage/storage_error.dart';

/// Turns anything that a Storage call threw into a [StorageError].
StorageError toStorageError(Object error, StackTrace stackTrace) =>
    switch (error) {
      StorageError() => error,
      // Before firebase_storage_platform_interface 6.1.1 an upload that does
      // not even start passes the exception of the platform on as it is.
      FirebaseException(:final code, :final message) ||
      PlatformException(:final code, :final message) => StorageError(
        _isNoConnection(code, message)
            ? StorageErrorCode.unavailable
            : storageErrorCodeOf(code),
        message: message,
        cause: error,
        stackTrace: stackTrace,
      ),
      ArgumentError() => StorageError(
        StorageErrorCode.invalidArgument,
        message: '$error',
        cause: error,
        stackTrace: stackTrace,
      ),
      // A bug, such as a TypeError. It knows no URL.
      Error() => StorageError(
        StorageErrorCode.unknown,
        message: '$error',
        cause: error,
        stackTrace: stackTrace,
      ),
      // On the web this is the exception of package:http, which holds the
      // download URL with its token, in the text and in a field.
      _ => StorageError(
        StorageErrorCode.unknown,
        message:
            'An exception that is not from Firebase. It is left out, because '
            'it can hold a secret download URL.',
        stackTrace: stackTrace,
      ),
    };

/// Whether iOS or macOS could not reach the server.
///
/// Their SDK never says 'retry-limit-exceeded', up to firebase-ios-sdk 13.3.0.
/// It writes the code of `NSURLErrorDomain` into the text of an unknown error,
/// and the plugin passes on only this text.
bool _isNoConnection(String code, String? message) =>
    code == 'unknown' &&
    _noConnectionCodes.contains(
      _appleUnknown.firstMatch(message ?? '')?.group(1),
    );

final _appleUnknown = RegExp(r'^Unexpected (-\d+) code from backend$');

const _noConnectionCodes = {
  '-1001', // timed out
  '-1003', // cannot find the host
  '-1004', // cannot connect to the host
  '-1005', // connection lost
  '-1009', // not connected to the internet
  '-1018', // roaming is off
  '-1019', // a phone call blocks the data
  '-1020', // mobile data is not allowed
};

/// Translates `FirebaseException.code`.
StorageErrorCode storageErrorCodeOf(String code) => switch (code) {
  // The second one comes from App Check.
  'unauthorized' || 'unauthorized-app' => StorageErrorCode.permissionDenied,
  'unauthenticated' => StorageErrorCode.unauthenticated,
  'object-not-found' => StorageErrorCode.notFound,
  'retry-limit-exceeded' => StorageErrorCode.unavailable,
  'canceled' => StorageErrorCode.cancelled,
  'download-size-exceeded' => StorageErrorCode.tooLarge,
  // The browser could not read the next part of the file.
  'cannot-slice-blob' => StorageErrorCode.unreadableFile,
  'invalid-argument' ||
  'invalid-argument-count' ||
  'invalid-event-name' ||
  'invalid-format' ||
  'invalid-root-operation' ||
  'invalid-url' => StorageErrorCode.invalidArgument,
  'bucket-not-found' ||
  'invalid-default-bucket' ||
  'no-bucket' ||
  'no-default-bucket' ||
  'project-not-found' => StorageErrorCode.bucketNotFound,
  'quota-exceeded' => StorageErrorCode.quotaExceeded,
  'invalid-checksum' || 'server-file-wrong-size' => StorageErrorCode.corrupted,
  // The first one is for a list on Windows.
  'unimplemented' ||
  'unsupported-environment' => StorageErrorCode.unsupportedPlatform,
  // 'app-deleted', 'internal-error', 'no-download-url', 'unknown', 'UNKNOWN'
  // and whatever a later SDK adds.
  _ => StorageErrorCode.unknown,
};
