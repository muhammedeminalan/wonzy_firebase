import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/storage/storage_error.dart';

/// What a `WonzyStorage` uploads. Everything, unless told otherwise.
///
/// ```dart
/// WonzyStorage(
///   FirebaseStorage.instance,
///   uploadPolicy: const StorageUploadPolicy(
///     maxBytes: 5 * 1024 * 1024,
///     allowedContentTypes: {'image/jpeg', 'image/png'},
///   ),
/// )
/// ```
///
/// An upload that breaks it fails before anything is sent. This saves the time
/// of the user, and protects nothing: whoever wants to can call the server
/// without this class. Only Security Rules protect the bucket, so write the
/// same limits there:
///
/// ```text
/// allow create, update: if request.resource.size <= 5 * 1024 * 1024
///     && request.resource.contentType in ['image/jpeg', 'image/png'];
/// ```
@immutable
final class StorageUploadPolicy {
  /// Creates a policy. [maxBytes] must be positive, and [allowedContentTypes]
  /// must not be empty.
  const StorageUploadPolicy({this.maxBytes, this.allowedContentTypes});

  /// The largest size that is uploaded, or `null` for any size.
  ///
  /// A larger file fails with [StorageErrorCode.tooLarge].
  final int? maxBytes;

  /// The content types that are uploaded, or `null` for any type.
  ///
  /// Another one fails with [StorageErrorCode.contentTypeNotAllowed]. They are
  /// compared letter by letter, as `in` does in Security Rules. What counts is
  /// the type that the caller names: nobody looks into the file.
  final Set<String>? allowedContentTypes;
}

/// Throws an [ArgumentError] when [policy] would let nothing through.
void checkUploadPolicy(StorageUploadPolicy policy) {
  final StorageUploadPolicy(:maxBytes, :allowedContentTypes) = policy;
  if (maxBytes != null && maxBytes <= 0) {
    throw ArgumentError.value(maxBytes, 'maxBytes', 'must be positive');
  }
  if (allowedContentTypes != null && allowedContentTypes.isEmpty) {
    throw ArgumentError.value(
      allowedContentTypes,
      'allowedContentTypes',
      'must not be empty',
    );
  }
}

/// Why [policy] forbids this upload, or `null` when it is fine.
StorageError? findUploadViolation(
  StorageUploadPolicy policy, {
  required int size,
  required String contentType,
}) {
  final StorageUploadPolicy(:maxBytes, :allowedContentTypes) = policy;
  if (allowedContentTypes != null &&
      !allowedContentTypes.contains(contentType)) {
    return StorageError(
      StorageErrorCode.contentTypeNotAllowed,
      message:
          'The policy allows ${allowedContentTypes.join(', ')}, '
          'not "$contentType".',
    );
  }
  if (maxBytes != null && size > maxBytes) {
    return StorageError(
      StorageErrorCode.tooLarge,
      message: 'The policy allows $maxBytes bytes, the file has $size.',
    );
  }
  return null;
}
