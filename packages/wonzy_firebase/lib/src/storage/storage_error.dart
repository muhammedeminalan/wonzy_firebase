import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// The outcome of a Storage call.
typedef StorageResult<T> = FireResult<T, StorageError>;

/// Why a Storage call failed.
///
/// A minor version can add values, so end a `switch` with `_`.
enum StorageErrorCode {
  /// Security Rules rejected the call, or App Check rejected a web app.
  ///
  /// Rules that read `resource` also reject a call for a file that does not
  /// exist, so this can come instead of [notFound].
  permissionDenied,

  /// Nobody is signed in, the session has ended, or App Check rejected the app
  /// on Android or an Apple platform.
  unauthenticated,

  /// There is no file at the path.
  notFound,

  /// The server cannot be reached.
  ///
  /// The SDK has tried again by itself before, in most cases: `WonzyStorage`
  /// says when. Windows does not tell this from other errors and returns
  /// [unknown], and so does a download on the web that breaks off.
  unavailable,

  /// The call was cancelled.
  cancelled,

  /// The file is larger than the call or the `StorageUploadPolicy` allows.
  tooLarge,

  /// The `StorageUploadPolicy` does not allow files of this type.
  ///
  /// Only this package returns it.
  contentTypeNotAllowed,

  /// There is no file at the local path.
  ///
  /// This is checked once, before the upload starts. When the app may not read
  /// the file, or the file disappears later, the SDK says [unknown].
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
  unsupportedPlatform,

  /// Any other error. Look at [StorageError.cause] and
  /// [StorageError.stackTrace].
  unknown,
}

/// A failed Storage call. Switch on [code].
final class StorageError extends FireError {
  /// Creates an error, for example to return a failure from a fake in a test.
  const StorageError(this.code, {this.message, this.cause, this.stackTrace});

  /// What went wrong.
  final StorageErrorCode code;

  @override
  final String? message;

  /// What the SDK threw, if anything.
  ///
  /// An exception that is not from Firebase is left out, because on the web it
  /// can hold a download URL, and whoever has this URL can read the file.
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
    StorageErrorCode.unsupportedPlatform ||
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
