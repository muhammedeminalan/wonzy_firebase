import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/storage/local_file_web.dart' as web;
import 'package:wonzy_firebase/storage.dart';

import '../support/storage_stubs.dart';

const _path = 'users/u1/avatar.jpg';

void main() {
  late Directory directory;
  late File file;
  late StubStorage sdk;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('wonzy_storage_');
    file = File('${directory.path}/a.jpg')..writeAsBytesSync([1, 2, 3, 4]);
    sdk = StubStorage();
  });
  tearDown(() => directory.deleteSync(recursive: true));

  test('sends the file with its metadata and knows its size', () async {
    final upload = WonzyStorage(sdk).uploadFile(
      _path,
      localPath: file.path,
      contentType: 'image/jpeg',
      cacheControl: 'no-cache',
      customMetadata: {'clubId': 'c1'},
    );

    expect(
      upload.state,
      const StorageUploadRunning(bytesTransferred: 0, totalBytes: 4),
    );
    expect(sdk.references.keys, [_path]);
    expect(sdk.upload.file?.path, file.path);
    expect(sdk.upload.metadata?.contentType, 'image/jpeg');
    expect(sdk.upload.metadata?.cacheControl, 'no-cache');
    expect(sdk.upload.metadata?.customMetadata, {'clubId': 'c1'});

    sdk.upload.succeed(totalBytes: 4);
    expect((await upload.result).dataOrNull, _path);
  });

  test('a local path without a file fails before the SDK is called', () async {
    for (final localPath in ['${directory.path}/b.jpg', directory.path, '']) {
      final upload = WonzyStorage(
        sdk,
      ).uploadFile(_path, localPath: localPath, contentType: 'image/jpeg');

      final result = await upload.result;
      expect(
        result.errorOrNull?.code,
        StorageErrorCode.unreadableFile,
        reason: localPath,
      );
    }
    expect(sdk.references, isEmpty);
  });

  test('a wrong path fails before the SDK is called', () async {
    final upload = WonzyStorage(
      sdk,
    ).uploadFile('', localPath: file.path, contentType: 'image/jpeg');

    final result = await upload.result;
    expect(result.errorOrNull?.code, StorageErrorCode.invalidArgument);
    expect(sdk.references, isEmpty);
  });

  test('the web says that it cannot do this', () {
    expect(
      web.openLocalFile(file.path).errorOrNull?.code,
      StorageErrorCode.unsupportedPlatform,
    );
  });
}
