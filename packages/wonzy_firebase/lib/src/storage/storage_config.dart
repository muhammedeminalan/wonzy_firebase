import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/storage/storage_upload_policy.dart';

/// Settings of a `WonzyStorage`.
///
/// Time limits are settings of the SDK: `WonzyStorage` says which.
@immutable
final class StorageConfig {
  /// Creates the settings.
  const StorageConfig({this.uploadPolicy = const StorageUploadPolicy()});

  /// Which files are uploaded. All of them by default.
  final StorageUploadPolicy uploadPolicy;
}
