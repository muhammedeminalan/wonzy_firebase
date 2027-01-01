import 'package:meta/meta.dart';

/// A file or a folder in a list.
@immutable
final class StorageEntry {
  /// Creates an entry, for example to return it from a fake in a test.
  const StorageEntry(this.path, {required this.isFolder});

  /// The full path in the bucket, such as `users/u1/avatar.jpg`. That of a
  /// folder has no `/` at the end.
  final String path;

  /// Whether this is a folder. Storage has no real ones: a folder is there as
  /// long as the path of a file goes through it.
  final bool isFolder;

  /// The last part of [path], such as `avatar.jpg`.
  String get name => path.split('/').last;

  @override
  bool operator ==(Object other) =>
      other is StorageEntry && other.path == path && other.isFolder == isFolder;

  @override
  int get hashCode => Object.hash(path, isFolder);

  @override
  String toString() => 'StorageEntry($path${isFolder ? '/' : ''})';
}
