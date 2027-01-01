import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/storage.dart';

import '../support/storage_stubs.dart';

const _path = 'users/u1/avatar.jpg';

void main() {
  late Directory directory;
  late StubStorage sdk;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('wonzy_storage_');
    sdk = StubStorage();
  });
  tearDown(() => directory.deleteSync(recursive: true));

  /// Both ways to upload [size] bytes.
  final uploads =
      <
        String,
        StorageUpload Function(WonzyStorage storage, int size, String type)
      >{
        'uploadBytes': (storage, size, type) =>
            storage.uploadBytes(_path, Uint8List(size), contentType: type),
        'uploadFile': (storage, size, type) {
          final file = File('${directory.path}/a')
            ..writeAsBytesSync(Uint8List(size));
          return storage.uploadFile(
            _path,
            localPath: file.path,
            contentType: type,
          );
        },
      };

  for (final MapEntry(key: name, value: upload) in uploads.entries) {
    group(name, () {
      void expectSent(WonzyStorage storage, int size, String type) {
        sdk.references.clear();
        upload(storage, size, type);

        expect(sdk.upload.metadata?.contentType, type);
      }

      Future<void> expectRejected(
        WonzyStorage storage,
        int size,
        String type,
        StorageErrorCode code,
      ) async {
        sdk.references.clear();
        final rejected = upload(storage, size, type);

        expect(rejected.state, isA<StorageUploadFailed>());
        expect(rejected.state.bytesTransferred, 0);
        expect(rejected.state.totalBytes, size);
        expect(await rejected.states.toList(), [rejected.state]);
        expect((await rejected.result).errorOrNull?.code, code);
        expect(sdk.references, isEmpty, reason: 'the SDK was called');
      }

      test('sends everything by default', () {
        final storage = WonzyStorage(sdk);

        expectSent(storage, 0, 'image/jpeg');
        expectSent(storage, 20 * 1024 * 1024, 'application/x-anything');
      });

      test('sends up to maxBytes and not one byte more', () async {
        final storage = WonzyStorage(
          sdk,
          config: const StorageConfig(
            uploadPolicy: StorageUploadPolicy(maxBytes: 10),
          ),
        );

        expectSent(storage, 9, 'image/jpeg');
        expectSent(storage, 10, 'image/jpeg');
        await expectRejected(
          storage,
          11,
          'image/jpeg',
          StorageErrorCode.tooLarge,
        );
      });

      test('sends only the allowed types, letter by letter', () async {
        final storage = WonzyStorage(
          sdk,
          config: const StorageConfig(
            uploadPolicy: StorageUploadPolicy(
              allowedContentTypes: {'image/jpeg', 'image/png'},
            ),
          ),
        );

        expectSent(storage, 1, 'image/jpeg');
        expectSent(storage, 1, 'image/png');
        for (final type in ['image/gif', 'image/JPEG', 'image/jpeg;a=b', '']) {
          await expectRejected(
            storage,
            1,
            type,
            StorageErrorCode.contentTypeNotAllowed,
          );
        }
      });
    });
  }

  test('a rejected upload says what the policy allows', () async {
    final storage = WonzyStorage(
      sdk,
      config: const StorageConfig(
        uploadPolicy: StorageUploadPolicy(
          maxBytes: 1,
          allowedContentTypes: {'image/jpeg', 'image/png'},
        ),
      ),
    );

    Future<String?> messageOf(int size, String type) async =>
        (await uploads['uploadBytes']!(
          storage,
          size,
          type,
        ).result).errorOrNull?.message;

    expect(
      await messageOf(2, 'text/html'),
      'The policy allows image/jpeg, image/png, not "text/html".',
    );
    expect(
      await messageOf(2, 'image/png'),
      'The policy allows 1 bytes, the file has 2.',
    );
  });

  test('a policy that allows nothing is a mistake of the programmer', () {
    for (final policy in const [
      StorageUploadPolicy(maxBytes: 0),
      StorageUploadPolicy(maxBytes: -1),
      StorageUploadPolicy(allowedContentTypes: {}),
    ]) {
      expect(
        () => WonzyStorage(sdk, config: StorageConfig(uploadPolicy: policy)),
        throwsArgumentError,
      );
    }
  });
}
