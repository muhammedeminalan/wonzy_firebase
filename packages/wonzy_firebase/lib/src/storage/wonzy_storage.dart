import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:wonzy_firebase/src/core/fire_result.dart';
import 'package:wonzy_firebase/src/storage/local_file.dart';
import 'package:wonzy_firebase/src/storage/sdk_upload.dart';
import 'package:wonzy_firebase/src/storage/storage_error.dart';
import 'package:wonzy_firebase/src/storage/storage_upload.dart';

/// Cloud Storage with typed results.
///
/// ```dart
/// final storage = WonzyStorage(FirebaseStorage.instance);
///
/// final upload = storage.uploadBytes(
///   'users/$uid/avatar.jpg',
///   bytes,
///   contentType: 'image/jpeg',
/// );
/// final result = await upload.result;
/// ```
///
/// No call throws: a failure is a [StorageError]. A path is the full path of a
/// file in the bucket, such as `users/u1/avatar.jpg`. An empty one, `.`, `..`,
/// one that ends with `/` and one with `//` or a line break in it fail with
/// [StorageErrorCode.invalidArgument].
///
/// There are no timeouts and no retries here, because the SDK has its own.
/// Without a connection it tries an upload or a download again for about 10
/// minutes and every other call for about 2 minutes. Then the call fails with
/// [StorageErrorCode.unavailable]. Nothing is queued for the next start of the
/// app. To wait less, change the SDK before the first call:
///
/// ```dart
/// FirebaseStorage.instance
///   ..setMaxUploadRetryTime(const Duration(minutes: 1))
///   ..setMaxOperationRetryTime(const Duration(seconds: 10));
/// ```
///
/// Two platforms differ. iOS and macOS do not try again when the device is
/// online and only the server cannot be found. On Windows, up to
/// firebase_storage 14.2.0, a call without a connection fails at once with
/// [StorageErrorCode.unknown], and the setters above do nothing.
final class WonzyStorage {
  /// Uses the bucket of a [FirebaseStorage].
  const WonzyStorage(this._storage);

  final FirebaseStorage _storage;

  /// Uploads [bytes] to [path]. The upload starts at once.
  ///
  /// A file that is there already is replaced, unless Security Rules forbid
  /// it. [contentType] is a MIME type such as `image/jpeg`. Browsers use it to
  /// show the file, and Security Rules can check it. [cacheControl] is the
  /// header that is sent with every download, for example
  /// `public, max-age=3600`. [customMetadata] is stored with the file.
  ///
  /// Holds the whole file in memory. Prefer [uploadFile] for a large one.
  StorageUpload uploadBytes(
    String path,
    Uint8List bytes, {
    required String contentType,
    String? cacheControl,
    Map<String, String> customMetadata = const {},
  }) {
    final fullPath = _filePath(path);
    if (fullPath == null) return SdkUpload.rejected(_invalidPath);
    final metadata = SettableMetadata(
      contentType: contentType,
      cacheControl: cacheControl,
      customMetadata: customMetadata,
    );
    return SdkUpload(
      path: fullPath,
      totalBytes: bytes.length,
      start: () => _storage.ref(fullPath).putData(bytes, metadata),
    );
  }

  /// Uploads the file at [localPath] on this device to [path], without reading
  /// it into memory. The upload starts at once.
  ///
  /// Fails with [StorageErrorCode.unreadableFile] when there is no file at
  /// [localPath], which has to be a path of the file system and not the URI of
  /// a content provider. Always fails with [StorageErrorCode.unsupported] on
  /// the web: use [uploadBytes] there.
  ///
  /// Do not change or delete the file before the upload has ended. Everything
  /// else is as in [uploadBytes].
  StorageUpload uploadFile(
    String path,
    String localPath, {
    required String contentType,
    String? cacheControl,
    Map<String, String> customMetadata = const {},
  }) {
    final fullPath = _filePath(path);
    if (fullPath == null) return SdkUpload.rejected(_invalidPath);
    final metadata = SettableMetadata(
      contentType: contentType,
      cacheControl: cacheControl,
      customMetadata: customMetadata,
    );
    return switch (openLocalFile(localPath)) {
      FireFailure(:final error) => SdkUpload.rejected(error),
      FireSuccess(data: (:final size, :final upload)) => SdkUpload(
        path: fullPath,
        totalBytes: size,
        start: () => upload(_storage.ref(fullPath), metadata),
      ),
    };
  }

  static const _invalidPath = StorageError(
    StorageErrorCode.invalidArgument,
    message: 'Not the path of a file.',
  );

  /// The path as the SDK writes it, or `null` when no file can have it.
  ///
  /// The SDK turns an empty path into the root of the bucket, and on the web it
  /// follows a path that is a URL, even into another bucket.
  static String? _filePath(String path) {
    final full = path.startsWith('/') ? path.substring(1) : path;
    final isValid =
        full.isNotEmpty &&
        full != '.' &&
        full != '..' &&
        !full.endsWith('/') &&
        !path.contains(_forbidden);
    return isValid ? full : null;
  }

  // Cloud Storage allows no line breaks in a name:
  // https://cloud.google.com/storage/docs/objects#naming
  static final _forbidden = RegExp(r'//|[\r\n]');
}
