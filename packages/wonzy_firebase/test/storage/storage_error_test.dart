import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/storage/storage_error.dart';

void main() {
  group('isUnexpected', () {
    const unexpected = {
      StorageErrorCode.invalidArgument,
      StorageErrorCode.bucketNotFound,
      StorageErrorCode.quotaExceeded,
      StorageErrorCode.corrupted,
      StorageErrorCode.unsupportedPlatform,
      StorageErrorCode.unknown,
    };

    for (final code in StorageErrorCode.values) {
      test('is ${unexpected.contains(code)} for ${code.name}', () {
        expect(StorageError(code).isUnexpected, unexpected.contains(code));
      });
    }
  });

  test('toString shows what is known', () {
    const short = StorageError(StorageErrorCode.notFound);
    const long = StorageError(StorageErrorCode.unknown, message: 'bad');

    expect('$short', 'StorageError(notFound)');
    expect('$long', 'StorageError(unknown, message: bad)');
  });
}
