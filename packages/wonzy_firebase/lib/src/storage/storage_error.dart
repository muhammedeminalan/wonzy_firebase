import 'package:wonzy_firebase/src/core/fire_error.dart';
import 'package:wonzy_firebase/src/core/fire_result.dart';

/// The outcome of a Storage call.
typedef StorageResult<T> = FireResult<T, StorageError>;

/// Why a Storage call failed.
enum StorageErrorCode {
  /// Security Rules rejected the call, or App Check rejected the app.
  ///
  /// Rules that read `resource` also reject a call for a file that does not
  /// exist, so this can come instead of [notFound].
  permissionDenied,

  /// Nobody is signed in, or the session has ended.
  unauthenticated,

  /// There is no file at the path.
  notFound,

  /// The server cannot be reached.
  ///
  /// The SDK has tried again by itself until its retry time was over.
  unavailable,

  /// The call was cancelled.
  cancelled,

  /// The file is larger than the call or the `StorageUploadPolicy` allows.
  tooLarge,

  /// The `StorageUploadPolicy` does not allow files of this type.
  ///
  /// Only this package returns it.
  contentTypeNotAllowed,

  /// The local file does not exist, cannot be read or has changed during the
  /// upload.
  unreadableFile,

  /// The call itself is wrong, for example an empty path.
  invalidArgument,

  /// The project has no Storage bucket, or the configured one does not exist.
  bucketNotFound,

  /// The quota of the bucket is used up.
  quotaExceeded,

  /// The server did not receive what was sent. Upload the file again.
  corrupted,

  /// The platform cannot do this, for example upload from a file path on the
  /// web.
  unsupported,

  /// Any other error of the SDK. Look at [StorageError.cause].
  unknown,
}

/// A failed Storage call. Switch on [code].
final class StorageError implements FireError {
  /// Creates an error, for example to return a failure from a fake in a test.
  const StorageError(this.code, {this.message, this.cause, this.stackTrace});

  /// What went wrong.
  final StorageErrorCode code;

  @override
  final String? message;

  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;

  @override
  bool get isUnexpected => switch (code) {
    StorageErrorCode.invalidArgument ||
    StorageErrorCode.bucketNotFound ||
    StorageErrorCode.quotaExceeded ||
    StorageErrorCode.corrupted ||
    StorageErrorCode.unsupported ||
    StorageErrorCode.unknown => true,
    StorageErrorCode.permissionDenied ||
    StorageErrorCode.unauthenticated ||
    StorageErrorCode.notFound ||
    StorageErrorCode.unavailable ||
    StorageErrorCode.cancelled ||
    StorageErrorCode.tooLarge ||
    StorageErrorCode.contentTypeNotAllowed ||
    StorageErrorCode.unreadableFile => false,
  };

  @override
  String toString() {
    final parts = [code.name, if (message != null) 'message: $message'];
    return 'StorageError(${parts.join(', ')})';
  }
}
