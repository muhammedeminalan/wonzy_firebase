import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/storage/sdk_upload.dart';
import 'package:wonzy_firebase/src/storage/storage_config.dart';
import 'package:wonzy_firebase/src/storage/storage_entry.dart';
import 'package:wonzy_firebase/src/storage/storage_error.dart';
import 'package:wonzy_firebase/src/storage/storage_error_mapper.dart';
import 'package:wonzy_firebase/src/storage/storage_file_info.dart';
import 'package:wonzy_firebase/src/storage/storage_page_cursor.dart';
import 'package:wonzy_firebase/src/storage/storage_upload.dart';
import 'package:wonzy_firebase/src/storage/storage_upload_policy.dart';
import 'package:wonzy_firebase/src/storage/upload_source.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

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
///   ..setMaxDownloadRetryTime(const Duration(minutes: 1))
///   ..setMaxOperationRetryTime(const Duration(seconds: 10));
/// ```
///
/// Two platforms differ. iOS and macOS do not try again when the device is
/// online and only the server cannot be found. On Windows, up to
/// firebase_storage 14.2.0, a call without a connection fails at once with
/// [StorageErrorCode.unknown], and the setters above do nothing.
final class WonzyStorage {
  /// Uses the bucket of [nativeStorage]. Create one and share it.
  ///
  /// Where one folder has other limits, create another one with its own
  /// [config]. Throws an [ArgumentError] when its policy allows nothing.
  WonzyStorage(
    this.nativeStorage, {
    StorageConfig config = const StorageConfig(),
  }) : _config = config {
    checkUploadPolicy(config.uploadPolicy);
  }

  /// The instance of the SDK, for what this package does not cover, such as
  /// changing the metadata of a file.
  ///
  /// Its calls throw a [FirebaseException] instead of returning a failure.
  final FirebaseStorage nativeStorage;
  final StorageConfig _config;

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
  }) => _upload(
    path,
    FireSuccess((
      size: bytes.length,
      upload: (to, metadata) => to.putData(bytes, metadata),
    )),
    contentType: contentType,
    cacheControl: cacheControl,
    customMetadata: customMetadata,
  );

  /// Uploads the file at [localPath] on this device to [path], without reading
  /// it into memory. The upload starts at once.
  ///
  /// Fails with [StorageErrorCode.unreadableFile] when there is no file at
  /// [localPath], which has to be a path of the file system and not the URI of
  /// a content provider. Always fails with
  /// [StorageErrorCode.unsupportedPlatform] on the web: use [uploadBytes]
  /// there.
  ///
  /// Do not change or delete the file before the upload has ended. The
  /// [StorageUploadPolicy] sees the size that the file has now: one that grows
  /// before it is sent passes, and only Security Rules can stop it. Everything
  /// else is as in [uploadBytes].
  StorageUpload uploadFile(
    String path, {
    required String localPath,
    required String contentType,
    String? cacheControl,
    Map<String, String> customMetadata = const {},
  }) => _upload(
    path,
    openLocalFile(localPath),
    contentType: contentType,
    cacheControl: cacheControl,
    customMetadata: customMetadata,
  );

  StorageUpload _upload(
    String path,
    StorageResult<UploadSource> source, {
    required String contentType,
    required String? cacheControl,
    required Map<String, String> customMetadata,
  }) {
    final fullPath = _filePath(path);
    if (fullPath == null) return SdkUpload.rejected(_invalidPath);
    switch (source) {
      case FireFailure(:final error):
        return SdkUpload.rejected(error);
      case FireSuccess(data: (:final size, :final upload)):
        final violation = findUploadViolation(
          _config.uploadPolicy,
          size: size,
          contentType: contentType,
        );
        if (violation != null) {
          return SdkUpload.rejected(violation, totalBytes: size);
        }
        final metadata = SettableMetadata(
          contentType: contentType,
          cacheControl: cacheControl,
          customMetadata: customMetadata,
        );
        return SdkUpload(
          path: fullPath,
          totalBytes: size,
          start: () => upload(nativeStorage.ref(fullPath), metadata),
        );
    }
  }

  /// The URL from which anyone can download the file at [path].
  ///
  /// It holds a secret token and no longer depends on Security Rules: whoever
  /// gets the URL can read the file, until the file is deleted or the token is
  /// revoked in the Firebase console. Fails with [StorageErrorCode.notFound]
  /// when there is no file.
  @useResult
  Future<StorageResult<String>> getDownloadUrl(String path) =>
      _call(path, (file) => file.getDownloadURL());

  /// Downloads the file at [path] into memory.
  ///
  /// Fails with [StorageErrorCode.tooLarge] when it has more than [maxBytes]
  /// bytes, 10 MiB by default. Do not raise it without need: the whole file
  /// has to fit into the memory of the device. Windows takes memory for
  /// [maxBytes] bytes before it starts, however small the file is.
  ///
  /// On the web the bucket needs a CORS configuration that allows the site. The
  /// SDK gets the content with one request that it does not try again. Without
  /// CORS, or when the connection breaks there, this fails with
  /// [StorageErrorCode.unknown].
  @useResult
  Future<StorageResult<Uint8List>> downloadBytes(
    String path, {
    int maxBytes = 10 * 1024 * 1024,
  }) async {
    if (maxBytes <= 0) return _invalid('maxBytes must be positive.');
    final result = await _call(path, (file) => file.getData(maxBytes));
    switch (result) {
      case FireSuccess(data: final bytes?) when bytes.length > maxBytes:
        // iOS and macOS compare the limit with the last progress report only,
        // and a small file can arrive before there is one.
        return FireFailure(_tooLarge(maxBytes));
      case FireSuccess(data: final bytes?):
        // Windows cuts a larger file off at the limit and calls it a success.
        if (!_isOn(TargetPlatform.windows) || bytes.length < maxBytes) {
          return FireSuccess(bytes);
        }
        return switch (await getFileInfo(path)) {
          FireFailure(:final error) => FireFailure(error),
          FireSuccess(:final data) when data.sizeBytes > maxBytes =>
            FireFailure(_tooLarge(maxBytes)),
          FireSuccess() => FireSuccess(bytes),
        };
      case FireSuccess():
        // What the SDK returns on the web.
        return FireFailure(_tooLarge(maxBytes));
      case FireFailure(:final error):
        // Only Android does not say that the file is too large. Elsewhere this
        // is often a lost connection, and a question would wait for it again.
        final isTooLarge =
            _isOn(TargetPlatform.android) &&
            error.code == StorageErrorCode.unknown &&
            await _isLargerThan(maxBytes, path);
        return FireFailure(isTooLarge ? _tooLarge(maxBytes) : error);
    }
  }

  static bool _isOn(TargetPlatform platform) =>
      !kIsWeb && defaultTargetPlatform == platform;

  Future<bool> _isLargerThan(int maxBytes, String path) async {
    final size = (await getFileInfo(path)).dataOrNull?.sizeBytes;
    return size != null && size > maxBytes;
  }

  static StorageError _tooLarge(int maxBytes) => StorageError(
    StorageErrorCode.tooLarge,
    message: 'The file has more than $maxBytes bytes.',
  );

  /// Asks the server about the file at [path].
  ///
  /// Fails with [StorageErrorCode.notFound] when there is none.
  @useResult
  Future<StorageResult<StorageFileInfo>> getFileInfo(String path) => _call(
    path,
    (file) async => _infoOf(file.fullPath, await file.getMetadata()),
  );

  /// Deletes the file at [path] for good. There is no way back.
  ///
  /// Fails with [StorageErrorCode.notFound] when there is none.
  @useResult
  Future<StorageResult<void>> hardDelete(String path) =>
      _call(path, (file) => file.delete());

  /// Lists the files and folders directly in the folder at [path]: first the
  /// folders of the page, then its files.
  ///
  /// The root of the bucket is the empty path. A folder that does not exist is
  /// an empty one. A page has at most [limit] entries, from 1 to 1000, and may
  /// have fewer or even none although there is another page. Each page is one
  /// request, so a smaller [limit] does not cost less.
  ///
  /// ```dart
  /// final first = await storage.getPage('users/$uid');
  /// final next = first.dataOrNull?.next;
  /// if (next != null) await storage.getPage('users/$uid', after: next);
  /// ```
  ///
  /// Give [PageResult.next] as [after] for the following page of the same
  /// folder. Any other cursor fails with [StorageErrorCode.invalidArgument].
  /// Needs Security Rules with `rules_version = '2'` that allow `list`. Always
  /// fails with [StorageErrorCode.unsupportedPlatform] on Windows.
  @useResult
  Future<StorageResult<PageResult<StorageEntry>>> getPage(
    String path, {
    int limit = 1000,
    PageCursor? after,
  }) async {
    if (path.contains('//')) return const FireFailure(_invalidPath);
    if (limit < 1 || limit > 1000) {
      return _invalid('limit must be from 1 to 1000.');
    }
    final folder = path.replaceAll(_outerSlashes, '');
    final String? token;
    switch (after) {
      case null:
        token = null;
      case StoragePageCursor()
          when after.bucket == nativeStorage.bucket && after.folder == folder:
        token = after.token;
      default:
        return _invalid('after is not a cursor of this folder.');
    }
    return _run(() async {
      final page = await nativeStorage
          .ref(folder)
          .list(ListOptions(maxResults: limit, pageToken: token));
      final next = page.nextPageToken;
      return PageResult(
        items: [
          for (final folder in page.prefixes)
            StorageEntry(folder.fullPath, isFolder: true),
          for (final file in page.items)
            StorageEntry(file.fullPath, isFolder: false),
        ],
        next: next == null
            ? null
            : StoragePageCursor(
                bucket: nativeStorage.bucket,
                folder: folder,
                token: next,
              ),
      );
    });
  }

  static final _outerSlashes = RegExp(r'^/|/$');

  static StorageFileInfo _infoOf(String path, FullMetadata metadata) =>
      StorageFileInfo(
        // Not metadata.fullPath, which Windows does not send.
        path: path,
        // Every platform sends it. Without it something is wrong: fail, do not
        // pretend that the file is empty.
        sizeBytes: metadata.size!,
        contentType: metadata.contentType,
        cacheControl: metadata.cacheControl,
        customMetadata: metadata.customMetadata ?? const {},
        createdAt: metadata.timeCreated?.toUtc(),
        updatedAt: metadata.updated?.toUtc(),
      );

  static FireFailure<T, StorageError> _invalid<T>(String message) =>
      FireFailure(
        StorageError(StorageErrorCode.invalidArgument, message: message),
      );

  /// Runs [call] with the file at [path].
  Future<StorageResult<T>> _call<T>(
    String path,
    Future<T> Function(Reference file) call,
  ) async {
    final fullPath = _filePath(path);
    if (fullPath == null) return const FireFailure(_invalidPath);
    return _run(() => call(nativeStorage.ref(fullPath)));
  }

  /// Runs [call] and turns what it throws into a failure.
  Future<StorageResult<T>> _run<T>(Future<T> Function() call) async {
    try {
      return FireSuccess(await call());
    } on Object catch (error, stackTrace) {
      return FireFailure(toStorageError(error, stackTrace));
    }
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
