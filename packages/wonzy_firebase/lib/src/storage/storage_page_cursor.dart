import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// Where the next page of a folder starts.
final class StoragePageCursor extends PageCursor {
  /// Continues the list of [folder] in [bucket] at [token].
  const StoragePageCursor({
    required this.bucket,
    required this.folder,
    required this.token,
  });

  /// The bucket that the page belongs to.
  final String bucket;

  /// The folder that the page belongs to. The token means nothing for another
  /// one.
  final String folder;

  /// `ListResult.nextPageToken` of the SDK.
  final String token;
}
