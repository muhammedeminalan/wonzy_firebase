import 'package:wonzy_firebase/src/storage/storage_error.dart';
import 'package:wonzy_firebase/src/storage/upload_source.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// A browser gives no access to the file system.
StorageResult<UploadSource> openLocalFile(String path) => const FireFailure(
  StorageError(
    StorageErrorCode.unsupportedPlatform,
    message: 'The web cannot upload from a file path. Use uploadBytes.',
  ),
);
