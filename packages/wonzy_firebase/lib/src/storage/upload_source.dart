import 'package:firebase_storage/firebase_storage.dart';

export 'local_file_web.dart' if (dart.library.io) 'local_file_io.dart';

/// What an upload sends: how large it is, and how the SDK uploads it.
///
/// Hides the `File` of `dart:io`, which the web does not have.
typedef UploadSource = ({
  int size,
  UploadTask Function(Reference to, SettableMetadata metadata) upload,
});
