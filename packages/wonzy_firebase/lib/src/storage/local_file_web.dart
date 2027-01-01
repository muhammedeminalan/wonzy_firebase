import 'package:wonzy_firebase/src/core/fire_result.dart';
import 'package:wonzy_firebase/src/storage/storage_error.dart';
import 'package:wonzy_firebase/src/storage/upload_source.dart';

/// A browser gives no access to the file system.
StorageResult<UploadSource> openLocalFile(String path) => const FireFailure(
  StorageError(
    StorageErrorCode.unsupported,
    message: 'The web cannot upload from a file path. Use uploadBytes.',
  ),
);
