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
        storageErrorCodeOf(code),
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
      _ => StorageError(
        StorageErrorCode.unknown,
        message: '$error',
        cause: error,
        stackTrace: stackTrace,
      ),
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
  'unimplemented' || 'unsupported-environment' => StorageErrorCode.unsupported,
  // 'app-deleted', 'internal-error', 'no-download-url', 'unknown', 'UNKNOWN'
  // and whatever a later SDK adds.
  _ => StorageErrorCode.unknown,
};
