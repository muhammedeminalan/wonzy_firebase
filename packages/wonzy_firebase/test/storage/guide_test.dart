// The code of doc/files.md, compiled and run.
//
// The code prints, as examples do.
// ignore_for_file: avoid_print, unused_result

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
}
