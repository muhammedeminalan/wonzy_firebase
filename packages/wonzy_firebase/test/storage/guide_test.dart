// The code of doc/files.md, compiled and run.
//
// The code prints, as examples do.
// ignore_for_file: avoid_print, unused_result

import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/storage.dart';

import '../support/snippets.dart';
import '../support/storage_stubs.dart';

void main() {
  const userId = 'u1';
  const path = 'users/u1/avatar.jpg';
  final bytes = Uint8List.fromList([1, 2, 3, 4]);
  late StubStorage sdk;
  late WonzyStorage storage;

  setUp(() {
    sdk = StubStorage();
    storage = WonzyStorage(
      sdk,
      config: const StorageConfig(
        uploadPolicy: StorageUploadPolicy(maxBytes: 4),
      ),
    );
  });

  test('every block is in this file', () {
    expectSnippets('doc/files.md', sources: ['test/storage/guide_test.dart']);
  });

  test('the code that needs an app gets as far as asking for it', () {
    expect(() {
      final storage = WonzyStorage(
        FirebaseStorage.instance,
        config: const StorageConfig(
          uploadPolicy: StorageUploadPolicy(
            maxBytes: 5 * 1024 * 1024,
            allowedContentTypes: {'image/jpeg', 'image/png'},
          ),
        ),
      );
      return storage;
    }, throwsA(isA<FirebaseException>()));
    expect(() async {
      final storage = WonzyStorage(FirebaseStorage.instance);
      final upload = storage.uploadBytes(
        path,
        bytes,
        contentType: 'image/jpeg',
      );
      final result = await upload.result;
      return result;
    }, throwsA(isA<FirebaseException>()));
  });

  Future<String> save(Uint8List bytes) async {
    final upload = storage.uploadBytes(
      'users/$userId/avatar.jpg',
      bytes,
      contentType: 'image/jpeg',
    );
    upload.states.listen(
      (state) => print('${(state.fraction * 100).round()} %'),
    );

    final text = switch (await upload.result) {
      FireSuccess() => 'Saved.',
      FireFailure(:final error) => switch (error.code) {
        StorageErrorCode.tooLarge => 'Please choose a smaller picture.',
        StorageErrorCode.contentTypeNotAllowed =>
          'Please choose a JPEG or a PNG.',
        StorageErrorCode.cancelled => 'You have stopped it.',
        _ => 'That did not work. Please try again.',
      },
    };
    return text;
  }

  test('uploads and shows the progress', () async {
    await expectLater(() async {
      final text = save(bytes);
      await pumpEventQueue();
      sdk.upload
        ..progress(2, 4)
        ..succeed(totalBytes: 4);
      expect(await text, 'Saved.');
      await pumpEventQueue();
    }, prints('0 %\n50 %\n100 %\n'));
  });

  test('has a text for a file that is too large', () async {
    await expectLater(() async {
      expect(await save(Uint8List(5)), 'Please choose a smaller picture.');
    }, prints(anything));
  });

  test('has a URL', () async {
    sdk.at(path).onGetDownloadUrl = () async => 'https://example.com/a';
    final url = await storage.getDownloadUrl(path);
    expect(url.dataOrNull, 'https://example.com/a');
  });

  test('lists and deletes', () async {
    var deleted = false;
    sdk.at('users/u1').onList = (_) async => StubListResult(files: [path]);
    sdk.at(path).onDelete = () async => deleted = true;
    await expectLater(() async {
      final page = await storage.getPage('users/$userId', limit: 20);
      for (final entry in page.dataOrNull?.items ?? const <StorageEntry>[]) {
        print(entry.path);
      }
      await storage.hardDelete(path);
    }, prints('$path\n'));
    expect(deleted, isTrue);
  });

  StorageUpload uploadVideo(String localPath) {
    const clubId = 'c1';
    final video = storage.uploadFile(
      'users/$userId/video.mp4',
      localPath: localPath,
      contentType: 'video/mp4',
      cacheControl: 'private, max-age=3600',
      customMetadata: {'clubId': clubId},
    );
    return video;
  }

  test('uploads a file of the device, and can wait and stop', () async {
    final folder = Directory.systemTemp.createTempSync('wonzy_guide');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/video.mp4')..writeAsBytesSync([1, 2]);
    final video = uploadVideo(file.path);
    await pumpEventQueue();
    await expectLater(() async {
      if (await video.pause()) print('Paused.');
      if (await video.resume()) print('It goes on.');
      if (await video.cancel()) print('Stopped for good.');
    }, prints('Paused.\nIt goes on.\nStopped for good.\n'));
    final sent = sdk.upload.metadata!;
    expect(sent.cacheControl, 'private, max-age=3600');
    expect(sent.customMetadata, {'clubId': 'c1'});
    expect(sent.contentType, 'video/mp4');
    expect(sdk.upload.file?.path, file.path);
    expect(sdk.upload.requests, ['pause', 'resume', 'cancel']);
  });

  test('says that there is no such file on the device', () async {
    final result = await uploadVideo('/no/such/file.mp4').result;
    expect(result.errorOrNull?.code, StorageErrorCode.unreadableFile);
  });

  test('has a text for every state', () async {
    String textOf(StorageUploadState state) => switch (state) {
      StorageUploadRunning(:final bytesTransferred, :final totalBytes) =>
        '$bytesTransferred of $totalBytes bytes',
      StorageUploadPaused() => 'Paused',
      StorageUploadSucceeded(:final path) => 'Saved as $path',
      StorageUploadCancelled() => 'Stopped',
      StorageUploadFailed(:final error) => 'Failed: ${error.code.name}',
    };

    final upload = storage.uploadBytes(path, bytes, contentType: 'image/jpeg');
    final texts = <String>[];
    upload.states.listen((state) => texts.add(textOf(state)));
    await pumpEventQueue();
    sdk.upload
      ..progress(2, 4)
      ..send(TaskState.paused, 2, 4)
      ..succeed(totalBytes: 4);
    await pumpEventQueue();
    expect(texts.sublist(1), ['2 of 4 bytes', 'Paused', 'Saved as $path']);

    const error = StorageError(StorageErrorCode.permissionDenied);
    expect(
      textOf(
        const StorageUploadFailed(error, bytesTransferred: 2, totalBytes: 4),
      ),
      'Failed: permissionDenied',
    );
    expect(
      textOf(const StorageUploadCancelled(bytesTransferred: 2, totalBytes: 4)),
      'Stopped',
    );
  });

  test('loads a file', () async {
    int? limit;
    sdk.at(path).onGetData = (maxSize) async {
      limit = maxSize;
      return bytes;
    };
    await expectLater(() async {
      final picture = await storage.downloadBytes(
        path,
        maxBytes: 2 * 1024 * 1024,
      );
      if (picture case FireSuccess(:final data)) print('${data.length} bytes');
    }, prints('4 bytes\n'));
    expect(limit, 2 * 1024 * 1024);
  });

  test('tells what the server knows', () async {
    sdk.at(path).onGetMetadata = () async => StubFullMetadata({
      'size': 4,
      'contentType': 'image/jpeg',
      'creationTimeMillis': 0,
      'updatedTimeMillis': 0,
      'customMetadata': {'clubId': 'c1'},
    });
    await expectLater(() async {
      final info = await storage.getFileInfo(path);
      if (info case FireSuccess(:final data)) {
        print(
          '${data.contentType}, ${data.sizeBytes} bytes, ${data.updatedAt}',
        );
        print(data.customMetadata['clubId']);
      }
    }, prints('image/jpeg, 4 bytes, 1970-01-01 00:00:00.000Z\nc1\n'));
  });

  test('can tell the SDK to try for a shorter time', () {
    storage.nativeStorage
      ..setMaxUploadRetryTime(const Duration(minutes: 1))
      ..setMaxDownloadRetryTime(const Duration(minutes: 1))
      ..setMaxOperationRetryTime(const Duration(seconds: 10));
    expect(sdk.retryTimes, const [
      Duration(minutes: 1),
      Duration(minutes: 1),
      Duration(seconds: 10),
    ]);
  });
}
