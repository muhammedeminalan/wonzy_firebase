import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/storage.dart';

import '../support/storage_stubs.dart';

const _path = 'users/u1/avatar.jpg';

/// The exception of package:http, which the SDK does not convert.
final class _ClientException implements Exception {
  const _ClientException(this.uri);

  final Uri uri;

  @override
  String toString() => 'ClientException: Failed to fetch, uri=$uri';
}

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
        'size': 1234,
        'contentType': 'image/jpeg',
        'cacheControl': 'no-cache',
        'customMetadata': {'clubId': 'c1'},
        'creationTimeMillis': 1000,
        'updatedTimeMillis': 2000,
      });

      final info = (await storage.getFileInfo(_path)).dataOrNull;

      expect(info?.path, _path);
      expect(info?.sizeBytes, 1234);
      expect(info?.contentType, 'image/jpeg');
      expect(info?.cacheControl, 'no-cache');
      expect(info?.customMetadata, {'clubId': 'c1'});
      expect(info?.createdAt, DateTime.utc(1970, 1, 1, 0, 0, 1));
      expect(info?.updatedAt, DateTime.utc(1970, 1, 1, 0, 0, 2));
      expect('$info', 'StorageFileInfo($_path, 1234 bytes, image/jpeg)');
    });

    test('has the path without a slash at the start', () async {
      sdk.at(_path).onGetMetadata = () async => StubFullMetadata({'size': 1});

      final info = (await storage.getFileInfo('/$_path')).dataOrNull;

      expect(info?.path, _path);
    });

    test('works for a file that only has a size', () async {
      sdk.at(_path).onGetMetadata = () async => StubFullMetadata({'size': 0});

      final info = (await storage.getFileInfo(_path)).dataOrNull;

      expect(info?.sizeBytes, 0);
      expect(info?.contentType, isNull);
      expect(info?.cacheControl, isNull);
      expect(info?.customMetadata, isEmpty);
      expect(info?.createdAt, isNull);
      expect(info?.updatedAt, isNull);
    });

    test('does not take a missing size for an empty file', () async {
      sdk.at(_path).onGetMetadata = () async => StubFullMetadata({});

      final result = await storage.getFileInfo(_path);

      expect(result.errorOrNull?.code, StorageErrorCode.unknown);
    });
  });

  test('getDownloadUrl is the URL of the SDK', () async {
    sdk.at(_path).onGetDownloadUrl = () async => 'https://host/o/a?token=t';

    expect(
      await storage.getDownloadUrl(_path),
      const FireSuccess<String, StorageError>('https://host/o/a?token=t'),
    );
  });

  test('hardDelete deletes the file', () async {
    var deleted = 0;
    sdk.at(_path).onDelete = () async {
      deleted++;
    };

    expect(
      await storage.hardDelete(_path),
      const FireSuccess<void, StorageError>(null),
    );
    expect(deleted, 1);
  });

  group('downloadBytes', () {
    final bytes = Uint8List.fromList([1, 2, 3]);

    test('returns the bytes and passes the limit on', () async {
      final limits = <int>[];
      sdk.at(_path).onGetData = (maxSize) async {
        limits.add(maxSize);
        return bytes;
      };

      expect((await storage.downloadBytes(_path)).dataOrNull, same(bytes));
      // The stub has no answer to a question for the size.
      final full = await storage.downloadBytes(_path, maxBytes: 3);

      expect(full.dataOrNull, same(bytes));
      expect(limits, [10 * 1024 * 1024, 3]);
    });

    test('an empty file is a success', () async {
      sdk.at(_path).onGetData = (_) async => Uint8List(0);

      expect((await storage.downloadBytes(_path)).dataOrNull, isEmpty);
    });

    // ReferenceWeb.getData, StorageReference.getBytes of Android, which ends
    // as 'unknown', and StorageErrorCode.downloadSizeExceeded of iOS.
    for (final (platform, getData) in <(String, Future<Uint8List?> Function())>[
      ('the web', () async => null),
      ('Android', () async => throw storageException('unknown')),
      ('iOS', () async => throw storageException('download-size-exceeded')),
    ]) {
      test('a file above the limit is tooLarge on $platform', () async {
        sdk.at(_path)
          ..onGetData = ((_) => getData())
          ..onGetMetadata = () async => StubFullMetadata({'size': 4});

        final result = await storage.downloadBytes(_path, maxBytes: 3);

        expect(result.errorOrNull?.code, StorageErrorCode.tooLarge);
      });
    }

    // StorageReference.checkSizeOverflow of firebase-ios-sdk 13.3.0 only reads
    // the progress that was reported last, and a small file can be faster.
    test('a file above the limit that came through is tooLarge', () async {
      sdk.at(_path).onGetData = (_) async => bytes;

      final result = await storage.downloadBytes(_path, maxBytes: 2);

      expect(result.errorOrNull?.code, StorageErrorCode.tooLarge);
    });

    for (final (label, getMetadata) in [
      ('the file fits', () async => StubFullMetadata({'size': 3})),
      ('nobody knows the size', () async => throw storageException('unknown')),
    ]) {
      test('an unknown error stays what it is when $label', () async {
        final exception = storageException('unknown', message: 'raw');
        sdk.at(_path)
          ..onGetData = ((_) async => throw exception)
          ..onGetMetadata = getMetadata;

        final result = await storage.downloadBytes(_path, maxBytes: 3);

        expect(result.errorOrNull?.code, StorageErrorCode.unknown);
        expect(result.errorOrNull?.cause, same(exception));
      });
    }

    test('an unknown error asks for the size only on Android', () async {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final asked = <TargetPlatform>[];

      for (final platform in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = platform;
        sdk.at(_path)
          ..onGetData = ((_) async => throw storageException('unknown'))
          ..onGetMetadata = () async {
            asked.add(platform);
            return StubFullMetadata({'size': 1});
          };
        final result = await storage.downloadBytes(_path);

        expect(result.errorOrNull?.code, StorageErrorCode.unknown);
      }

      expect(asked, [TargetPlatform.android]);
    });

    // GetBytesResponse in storage/src/desktop/curl_requests.cc of
    // firebase-cpp-sdk 14.2.0 fills the buffer and then reports a success.
    group('on Windows, which cuts a file off at the limit,', () {
      setUp(() {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        sdk.at(_path).onGetData = (_) async => bytes;
      });
      tearDown(() => debugDefaultTargetPlatformOverride = null);

      test('a part of a file is tooLarge', () async {
        sdk.at(_path).onGetMetadata = () async => StubFullMetadata({'size': 4});

        final result = await storage.downloadBytes(_path, maxBytes: 3);

        expect(result.errorOrNull?.code, StorageErrorCode.tooLarge);
      });

      test('a file that just fits is a success', () async {
        sdk.at(_path).onGetMetadata = () async => StubFullMetadata({'size': 3});

        final result = await storage.downloadBytes(_path, maxBytes: 3);

        expect(result.dataOrNull, same(bytes));
      });

      test('bytes that may be a part are a failure', () async {
        sdk.at(_path).onGetMetadata = () async =>
            throw storageException('unauthorized');

        final result = await storage.downloadBytes(_path, maxBytes: 3);

        expect(result.errorOrNull?.code, StorageErrorCode.permissionDenied);
      });

      test('a smaller file needs no question', () async {
        // The stub has no answer for it.
        final result = await storage.downloadBytes(_path, maxBytes: 4);

        expect(result.dataOrNull, same(bytes));
      });
    });

    test('a failure does not show the download URL', () async {
      // ReferenceWeb.getData gets the bytes from the download URL.
      final url = Uri.parse('https://host/v0/b/b/o/a?alt=media&token=t0k3n');
      sdk.at(_path).onGetData = (_) async => throw _ClientException(url);

      final result = await storage.downloadBytes(_path);

      final error = result.errorOrNull;
      expect(error?.code, StorageErrorCode.unknown);
      expect(error?.isUnexpected, isTrue);
      expect(error?.cause, isNull);
      expect(
        '$result $error ${error?.message}',
        allOf(isNot(contains('t0k3n')), isNot(contains('://'))),
      );
    });

    test('other errors do not ask for the size', () async {
      var questions = 0;
      sdk.at(_path)
        ..onGetData = ((_) async => throw storageException('unauthorized'))
        ..onGetMetadata = () async {
          questions++;
          return StubFullMetadata({'size': 1});
        };

      final result = await storage.downloadBytes(_path);

      expect(result.errorOrNull?.code, StorageErrorCode.permissionDenied);
      expect(questions, 0);
    });

    test('a limit that lets nothing through is an invalid argument', () async {
      for (final maxBytes in [0, -1]) {
        final result = await storage.downloadBytes(_path, maxBytes: maxBytes);

        expect(result.errorOrNull?.code, StorageErrorCode.invalidArgument);
      }
      expect(sdk.references, isEmpty);
    });
  });

  final calls = <String, Future<StorageResult<Object?>> Function(String path)>{
    'metadata': (path) => storage.getFileInfo(path),
    'downloadUrl': (path) => storage.getDownloadUrl(path),
    'downloadBytes': (path) => storage.downloadBytes(path),
    'hardDelete': (path) => storage.hardDelete(path),
  };
  void answerAll(Future<Never> Function() answer) => sdk.at(_path)
    ..onGetMetadata = answer
    ..onGetDownloadUrl = answer
    ..onGetData = ((_) => answer())
    ..onDelete = answer;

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
