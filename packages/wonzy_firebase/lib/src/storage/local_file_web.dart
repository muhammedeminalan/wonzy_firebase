import 'package:wonzy_firebase/src/core/fire_result.dart';
import 'package:wonzy_firebase/src/storage/local_file.dart';
import 'package:wonzy_firebase/src/storage/storage_error.dart';

/// A browser gives no access to the file system.
StorageResult<LocalFile> openLocalFile(String path) => const FireFailure(
  StorageError(
    StorageErrorCode.unsupported,
    message: 'The web cannot upload from a file path. Use uploadBytes.',
  ),
);
