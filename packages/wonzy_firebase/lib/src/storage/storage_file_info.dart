import 'package:meta/meta.dart';

/// What the server knows about a file.
@immutable
final class StorageFileInfo {
  /// Creates the information, for example to return it from a fake in a test.
  const StorageFileInfo({
    required this.path,
    required this.sizeBytes,
    this.contentType,
    this.cacheControl,
    this.customMetadata = const {},
    this.createdAt,
    this.updatedAt,
  });

  /// The full path of the file in its bucket.
  final String path;

  /// How large the file is.
  final int sizeBytes;

  /// The MIME type given at the upload, such as `image/jpeg`. Nobody has
  /// compared it with the content.
  final String? contentType;

  /// The header that is sent with every download.
  final String? cacheControl;

  /// What the app stored with the file.
  final Map<String, String> customMetadata;

  /// When this content was uploaded, in UTC.
  final DateTime? createdAt;

  /// When the metadata was changed last, in UTC.
  final DateTime? updatedAt;

  @override
  String toString() => 'StorageFileInfo($path, $sizeBytes bytes, $contentType)';
}
