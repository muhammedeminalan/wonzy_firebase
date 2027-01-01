import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/storage.dart';

import '../support/storage_stubs.dart';

const _path = 'users/u1/avatar.jpg';

void main() {
  late StubStorage sdk;
  late WonzyStorage storage;

  setUp(() {
    sdk = StubStorage();
    storage = WonzyStorage(sdk);
  });

  group('metadata', () {
    test('has everything that the server sends, with times in UTC', () async {
      sdk.at(_path).onGetMetadata = () async => StubFullMetadata({
        'fullPath': _path,
        'size': 1234,
        'contentType': 'image/jpeg',
        'cacheControl': 'no-cache',
        'customMetadata': {'clubId': 'c1'},
        'creationTimeMillis': 1000,
        'updatedTimeMillis': 2000,
      });

      final info = (await storage.metadata(_path)).dataOrNull;

      expect(info?.path, _path);
      expect(info?.sizeBytes, 1234);
      expect(info?.contentType, 'image/jpeg');
      expect(info?.cacheControl, 'no-cache');
      expect(info?.customMetadata, {'clubId': 'c1'});
      expect(info?.createdAt, DateTime.utc(1970, 1, 1, 0, 0, 1));
      expect(info?.updatedAt, DateTime.utc(1970, 1, 1, 0, 0, 2));
      expect('$info', 'StorageFileInfo($_path, 1234 bytes, image/jpeg)');
    });

    test('works for a file that only has a size', () async {
      sdk.at(_path).onGetMetadata = () async =>
          StubFullMetadata({'fullPath': _path, 'size': 0});

      final info = (await storage.metadata(_path)).dataOrNull;

      expect(info?.sizeBytes, 0);
      expect(info?.contentType, isNull);
      expect(info?.cacheControl, isNull);
      expect(info?.customMetadata, isEmpty);
      expect(info?.createdAt, isNull);
      expect(info?.updatedAt, isNull);
    });

    test('does not take a missing size for an empty file', () async {
      sdk.at(_path).onGetMetadata = () async =>
          StubFullMetadata({'fullPath': _path});

      final result = await storage.metadata(_path);

      expect(result.errorOrNull?.code, StorageErrorCode.unknown);
    });
  });

  test('downloadUrl is the URL of the SDK', () async {
    sdk.at(_path).onGetDownloadUrl = () async => 'https://host/o/a?token=t';

    expect(
      await storage.downloadUrl(_path),
      const FireSuccess<String, StorageError>('https://host/o/a?token=t'),
    );
  });

  final calls = <String, Future<StorageResult<Object?>> Function(String path)>{
    'metadata': (path) => storage.metadata(path),
    'downloadUrl': (path) => storage.downloadUrl(path),
  };
  void answerAll(Future<Never> Function() answer) => sdk.at(_path)
    ..onGetMetadata = answer
    ..onGetDownloadUrl = answer;

  for (final MapEntry(key: name, value: call) in calls.entries) {
    test('$name returns the error of the SDK', () async {
      final exception = storageException('object-not-found', message: 'raw');
      answerAll(() async => throw exception);

      final error = (await call(_path)).errorOrNull;

      expect(error?.code, StorageErrorCode.notFound);
      expect(error?.message, 'raw');
      expect(error?.cause, same(exception));
    });

    test('$name returns what is thrown before the call starts', () async {
      sdk.refError = storageException('invalid-url');

      final result = await call(_path);

      expect(result.errorOrNull?.code, StorageErrorCode.invalidArgument);
    });

    for (final path in ['', '/', 'a/', 'a//b', 'https://host/a']) {
      test('$name of "$path" fails before the SDK is called', () async {
        final result = await call(path);

        expect(result.errorOrNull?.code, StorageErrorCode.invalidArgument);
        expect(sdk.references, isEmpty);
      });
    }
  }
}
