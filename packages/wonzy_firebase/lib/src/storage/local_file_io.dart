import 'dart:io';

import 'package:wonzy_firebase/src/storage/storage_error.dart';
import 'package:wonzy_firebase/src/storage/upload_source.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// Looks at the file at [path] in the file system.
StorageResult<UploadSource> openLocalFile(String path) {
  final stat = FileStat.statSync(path);
  if (stat.type != FileSystemEntityType.file) {
    return const FireFailure(
      StorageError(
        StorageErrorCode.unreadableFile,
        message: 'There is no file to upload at the local path.',
      ),
    );
  }
  return FireSuccess((
    size: stat.size,
    upload: (to, metadata) => to.putFile(File(path), metadata),
  ));
}
