import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/storage.dart';

import '../support/storage_stubs.dart';

const _path = 'users/u1/avatar.jpg';
final _bytes = Uint8List.fromList([1, 2, 3, 4]);

StorageUploadRunning _running(int bytesTransferred) =>
    StorageUploadRunning(bytesTransferred: bytesTransferred, totalBytes: 4);

const _succeeded = StorageUploadSucceeded(path: _path, totalBytes: 4);

void main() {
  late StubStorage sdk;

  setUp(() => sdk = StubStorage());

  StorageUpload start() =>
      WonzyStorage(sdk).uploadBytes(_path, _bytes, contentType: 'image/jpeg');

  group('uploadBytes', () {
    test('sends the bytes with their metadata to the path', () {
      WonzyStorage(sdk).uploadBytes(
        _path,
        _bytes,
        contentType: 'image/jpeg',
        cacheControl: 'public, max-age=3600',
        customMetadata: {'clubId': 'c1'},
      );

      expect(sdk.references.keys, [_path]);
      final task = sdk.upload;
      expect(task.data, same(_bytes));
      expect(task.metadata?.asMap(), {
        'cacheControl': 'public, max-age=3600',
        'contentDisposition': null,
        'contentEncoding': null,
        'contentLanguage': null,
        'contentType': 'image/jpeg',
        'customMetadata': {'clubId': 'c1'},
      });
    });

    test('a slash at the start of the path is not part of it', () async {
      final upload = WonzyStorage(
        sdk,
      ).uploadBytes('/$_path', _bytes, contentType: 'image/jpeg');
      sdk.upload.succeed();

      expect(sdk.references.keys, [_path]);
      expect((await upload.result).dataOrNull, _path);
    });

    for (final path in [
      '',
      '/',
      'a/',
      '//a',
      'a//b',
      'gs://other/a',
      '.',
      '..',
      '/..',
      'a\nb',
      'a\rb',
    ]) {
      test(
        'the path ${jsonEncode(path)} fails before the SDK is called',
        () async {
          final upload = WonzyStorage(
            sdk,
          ).uploadBytes(path, _bytes, contentType: 'image/jpeg');

          expect(upload.state, isA<StorageUploadFailed>());
          final result = await upload.result;
          expect(result.errorOrNull?.code, StorageErrorCode.invalidArgument);
          expect(sdk.references, isEmpty);
        },
      );
    }

    for (final path in ['.hidden', '...', 'a/..', 'a b/ç.jpg']) {
      test('the path "$path" is fine', () {
        WonzyStorage(sdk).uploadBytes(path, _bytes, contentType: 'image/jpeg');

        expect(sdk.references.keys, [path]);
      });
    }

    test('an exception at the start is a failure', () async {
      sdk.refError = storageException('invalid-url', message: 'raw');

      final result = await start().result;

      expect(result.errorOrNull?.code, StorageErrorCode.invalidArgument);
      expect(result.errorOrNull?.cause, same(sdk.refError));
    });
  });

  group('result', () {
    test('is the path after a success', () async {
      final upload = start();
      sdk.upload.succeed(totalBytes: 4);

      expect(
        await upload.result,
        const FireSuccess<String, StorageError>(_path),
      );
    });

    test('is the error of the SDK after a failure', () async {
      final exception = storageException('unauthorized', message: 'raw');
      final upload = start();
      sdk.upload.fail(exception);

      final error = (await upload.result).errorOrNull;
      expect(error?.code, StorageErrorCode.permissionDenied);
      expect(error?.message, 'raw');
      expect(error?.cause, same(exception));
      expect('${error?.stackTrace}', contains('the stack of the SDK'));
    });

    test('is a failure when the SDK stops without an outcome', () async {
      final upload = start();
      sdk.upload.end();

      final error = (await upload.result).errorOrNull;
      expect(error?.code, StorageErrorCode.unknown);
      expect(error?.message, contains('without an outcome'));
    });
  });

  group('states', () {
    test('show the progress and then the success', () async {
      final upload = start();
      final states = upload.states.toList();
      sdk.upload
        ..progress(1, 4)
        ..progress(4, 4)
        ..succeed(totalBytes: 4);

      expect(await states, [_running(0), _running(1), _running(4), _succeeded]);
      expect(upload.state, _succeeded);
    });

    test('keep the progress of a failed upload', () async {
      final upload = start();
      final states = upload.states.toList();
      sdk.upload
        ..progress(3, 4)
        ..fail(storageException('retry-limit-exceeded'));

      final last = (await states).last;
      expect(last, same(upload.state));
      expect(
        last,
        isA<StorageUploadFailed>()
            .having((s) => s.error.code, 'code', StorageErrorCode.unavailable)
            .having((s) => s.bytesTransferred, 'bytesTransferred', 3)
            .having((s) => s.totalBytes, 'totalBytes', 4),
      );
    });

    test('use the size of the bytes while the SDK does not know it', () {
      final upload = start();

      for (final unknown in [0, -1]) {
        sdk.upload.progress(1, unknown);

        expect(upload.state, _running(1));
      }
    });

    test('end with the size that the SDK has sent', () async {
      final upload = start();
      sdk.upload.succeed(totalBytes: 5);

      expect(
        upload.state,
        const StorageUploadSucceeded(path: _path, totalBytes: 5),
      );
    });

    test('start with the current state for a later listener', () async {
      final upload = start();
      sdk.upload.progress(2, 4);
      final states = upload.states.toList();
      sdk.upload.succeed(totalBytes: 4);

      expect(await states, [_running(2), _succeeded]);
    });

    test('are only the last one for a listener after the end', () async {
      final upload = start();
      sdk.upload.succeed(totalBytes: 4);
      await upload.result;

      expect(await upload.states.toList(), [_succeeded]);
      expect(await upload.states.toList(), [_succeeded]);
    });

    test('have one end for a listener that comes with the end', () async {
      final upload = start();
      sdk.upload.succeed(totalBytes: 4);

      expect(await upload.states.toList(), [_succeeded]);
    });

    test('are one stream, so that a rebuild does not start again', () {
      final upload = start();

      expect(upload.states, same(upload.states));
    });

    test('go on for the others when one listener leaves', () async {
      final upload = start();
      final first = upload.states.listen((_) {});
      final second = upload.states.toList();
      await first.cancel();
      sdk.upload.succeed(totalBytes: 4);

      expect(await second, [_running(0), _succeeded]);
    });

    test('reach the others when one listener throws', () async {
      final unhandled = <Object>[];
      await runZonedGuarded(() async {
        final upload = start();
        upload.states.listen((_) => throw const FormatException('of the app'));
        final others = upload.states.toList();
        sdk.upload
          ..progress(1, 4)
          ..succeed(totalBytes: 4);

        expect(await others, [_running(0), _running(1), _succeeded]);
        expect((await upload.result).isSuccess, isTrue);
      }, (error, _) => unhandled.add(error));

      expect(unhandled, everyElement(isFormatException));
      expect(unhandled, hasLength(3));
    });

    test('nothing follows the end, whatever the SDK sends', () async {
      final upload = start();
      final states = upload.states.toList();
      sdk.upload
        ..sendError(storageException('unauthorized'))
        ..progress(4, 4)
        ..sendError(storageException('unknown'))
        ..succeed(totalBytes: 4);

      expect(await states, [_running(0), isA<StorageUploadFailed>()]);
      expect(upload.state, isA<StorageUploadFailed>());
      expect(
        (await upload.result).errorOrNull?.code,
        StorageErrorCode.permissionDenied,
      );
    });
  });

  test(
    'the SDK keeps a listener when the last one of the app leaves',
    () async {
      final upload = start();
      final subscription = upload.states.listen((_) {});
      await pumpEventQueue();
      await subscription.cancel();

      expect(sdk.upload.hasListener, isTrue);
    },
  );

  test('a failure that nobody looks at is not an unhandled error', () async {
    final unhandled = <Object>[];
    await runZonedGuarded(() async {
      start();
      sdk.upload.fail(storageException('unauthorized'));
      await pumpEventQueue();
    }, (error, _) => unhandled.add(error));

    expect(unhandled, isEmpty);
  });
}
