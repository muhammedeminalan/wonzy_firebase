import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart' show TaskState;
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/storage.dart';

import '../support/storage_stubs.dart';

const _path = 'users/u1/avatar.jpg';
const _running = StorageUploadRunning(bytesTransferred: 0, totalBytes: 4);
const _cancelled = StorageUploadCancelled(bytesTransferred: 0, totalBytes: 4);
const _succeeded = StorageUploadSucceeded(path: _path, totalBytes: 4);

void main() {
  late StubStorage sdk;

  setUp(() => sdk = StubStorage());

  StorageUpload start() => WonzyStorage(
    sdk,
  ).uploadBytes(_path, Uint8List(4), contentType: 'image/jpeg');

  group('pause and resume', () {
    test('the states follow what the SDK does', () async {
      final upload = start();
      final states = upload.states.toList();

      expect(await upload.pause(), isTrue);
      sdk.upload.send(TaskState.paused, 1, 4);
      expect(await upload.resume(), isTrue);
      sdk.upload
        ..progress(2, 4)
        ..succeed(totalBytes: 4);

      expect(await states, const [
        _running,
        StorageUploadPaused(bytesTransferred: 1, totalBytes: 4),
        StorageUploadRunning(bytesTransferred: 1, totalBytes: 4),
        StorageUploadRunning(bytesTransferred: 2, totalBytes: 4),
        _succeeded,
      ]);
      expect(sdk.upload.requests, ['pause', 'resume']);
    });

    test('resume is a change also when the SDK sends nothing for it', () async {
      // The plugin for iOS and macOS only sends the next progress.
      final upload = start();
      final states = upload.states.toList();
      sdk.upload.send(TaskState.paused, 1, 4);

      expect(await upload.resume(), isTrue);
      expect(
        upload.state,
        const StorageUploadRunning(bytesTransferred: 1, totalBytes: 4),
      );
      sdk.upload
        // What Android sends for it changes nothing any more.
        ..progress(1, 4)
        ..succeed(totalBytes: 4);

      expect(await states, const [
        _running,
        StorageUploadPaused(bytesTransferred: 1, totalBytes: 4),
        StorageUploadRunning(bytesTransferred: 1, totalBytes: 4),
        _succeeded,
      ]);
    });

    test('the upload stays paused when the SDK does not resume it', () async {
      final upload = start();
      sdk.upload
        ..onResume = (() async => false)
        ..send(TaskState.paused, 1, 4);

      expect(await upload.resume(), isFalse);
      expect(
        upload.state,
        const StorageUploadPaused(bytesTransferred: 1, totalBytes: 4),
      );
    });

    final requests = <String, Future<bool> Function(StorageUpload upload)>{
      'pause': (upload) => upload.pause(),
      'resume': (upload) => upload.resume(),
    };
    for (final MapEntry(key: name, value: request) in requests.entries) {
      void answer(Future<bool> Function() answer) => sdk.upload
        ..onPause = answer
        ..onResume = answer;

      test('$name is false when the SDK did not do it', () async {
        final upload = start();
        answer(() async => false);

        expect(await request(upload), isFalse);
        expect(upload.state, _running);
      });

      test('$name is false when the SDK throws', () async {
        final upload = start();
        // What the web does when the upload ends first.
        answer(() async => throw StateError('No element'));

        expect(await request(upload), isFalse);
        expect(upload.state, _running);
      });

      test('$name is false when the upload ends meanwhile', () async {
        final upload = start();
        final reply = Completer<bool>();
        answer(() => reply.future);
        final done = request(upload);
        sdk.upload.succeed(totalBytes: 4);
        reply.complete(true);

        expect(await done, isFalse);
      });
    }
  });

  group('cancel', () {
    test('ends the upload as cancelled', () async {
      final upload = start();
      final states = upload.states.toList();
      sdk.upload
        ..progress(3, 4)
        ..onCancel = () async {
          sdk.upload.fail(storageException('canceled'));
          return true;
        };

      expect(await upload.cancel(), isTrue);

      expect((await states).skip(2), const [
        StorageUploadCancelled(bytesTransferred: 3, totalBytes: 4),
      ]);
      expect(
        (await upload.result).errorOrNull?.code,
        StorageErrorCode.cancelled,
      );
    });

    test('ends the upload when the SDK sends nothing for it', () async {
      final upload = start();
      final states = upload.states.toList();

      expect(await upload.cancel(), isTrue);

      expect(await states, [_running, _cancelled]);
      expect(sdk.upload.hasListener, isFalse);
    });

    test('is false when the upload was faster', () async {
      final upload = start();
      final reply = Completer<bool>();
      sdk.upload.onCancel = () => reply.future;
      final cancelled = upload.cancel();
      sdk.upload.succeed(totalBytes: 4);
      reply.complete(true);

      expect(await cancelled, isFalse);
      expect(upload.state, _succeeded);
      expect((await upload.result).dataOrNull, _path);
    });

    for (final (label, answer) in <(String, Future<bool> Function())>[
      ('says no', () async => false),
      ('throws', () async => throw storageException('unknown')),
    ]) {
      test('the upload goes on when the SDK $label', () async {
        final upload = start();
        sdk.upload.onCancel = answer;

        expect(await upload.cancel(), isFalse);
        expect(upload.state, _running);
        expect(sdk.upload.hasListener, isTrue);

        sdk.upload.succeed(totalBytes: 4);
        expect((await upload.result).isSuccess, isTrue);
      });
    }

    test('can be called again', () async {
      final upload = start();

      expect(await upload.cancel(), isTrue);
      expect(await upload.cancel(), isTrue);
      expect(sdk.upload.requests, ['cancel']);
    });
  });

  test('an upload that ends by itself as cancelled is not a failure', () {
    final ends = <String, void Function(StubUpload upload)>{
      'an error': (upload) => upload.fail(storageException('canceled')),
      'a snapshot': (upload) => upload.send(TaskState.canceled),
      'only the end of the stream': (upload) => upload
        ..snapshotState = TaskState.canceled
        ..end(),
    };

    for (final MapEntry(key: label, value: end) in ends.entries) {
      sdk = StubStorage();
      final upload = start();
      end(sdk.upload);

      expect(upload.state, _cancelled, reason: label);
    }
  });

  test('a snapshot of an error waits for the error', () async {
    final upload = start();
    sdk.upload.send(TaskState.error);
    expect(upload.state, _running);

    sdk.upload.fail(storageException('unauthorized'));
    expect(
      (await upload.result).errorOrNull?.code,
      StorageErrorCode.permissionDenied,
    );
  });

  test('the SDK is not asked after the end', () async {
    final upload = start();
    sdk.upload.succeed(totalBytes: 4);

    expect(await upload.pause(), isFalse);
    expect(await upload.resume(), isFalse);
    expect(await upload.cancel(), isFalse);
    expect(sdk.upload.requests, isEmpty);
    expect(upload.state, _succeeded);
  });

  test('an upload that never started can be controlled too', () async {
    final upload = WonzyStorage(
      sdk,
    ).uploadBytes('', Uint8List(4), contentType: 'image/jpeg');

    expect(await upload.pause(), isFalse);
    expect(await upload.resume(), isFalse);
    expect(await upload.cancel(), isFalse);
  });

  group('whatever the order of the events, an upload ends once:', () {
    final events = <String, Future<void> Function(Completer<bool> reply)>{
      'reply to cancel': (reply) async => reply.complete(true),
      'success': (_) async => sdk.upload.send(TaskState.success, 4, 4),
      'cancelled': (_) async =>
          sdk.upload.sendError(storageException('canceled')),
      'failure': (_) async => sdk.upload.sendError(storageException('unknown')),
    };
    const firstEnd = {
      'reply to cancel': StorageUploadCancelled,
      'success': StorageUploadSucceeded,
      'cancelled': StorageUploadCancelled,
      'failure': StorageUploadFailed,
    };

    for (final order in _arrangements(events.keys.toList())) {
      test(order.isEmpty ? 'nothing' : order.join(', '), () async {
        final unhandled = <Object>[];
        await runZonedGuarded(() async {
          final upload = start();
          final early = upload.states.toList();
          final reply = Completer<bool>();
          sdk.upload.onCancel = () => reply.future;
          final cancelled = upload.cancel();
          final during = <Future<List<StorageUploadState>>>[];

          for (final name in order) {
            await events[name]!(reply);
            during.add(upload.states.toList());
            await pumpEventQueue();
          }
          sdk.upload.end();
          if (!reply.isCompleted) reply.complete(false);
          await pumpEventQueue();

          final end = upload.state;
          final type = order.isEmpty
              ? StorageUploadFailed
              : firstEnd[order.first];
          expect(end.runtimeType, type);
          expect(await early, [_running, end]);
          expect(await upload.states.toList(), [end]);
          for (final states in during) {
            expect((await states).where((state) => state.isFinal), [end]);
          }
          expect(await cancelled, end is StorageUploadCancelled);
          expect((await upload.result).isSuccess, end == _succeeded);
        }, (error, _) => unhandled.add(error));

        expect(unhandled, isEmpty);
      });
    }
  });
}

/// Every way to pick some of [items] in some order.
Iterable<List<String>> _arrangements(List<String> items) sync* {
  yield [];
  for (final first in items) {
    final others = items.where((item) => item != first).toList();
    for (final rest in _arrangements(others)) {
      yield [first, ...rest];
    }
  }
}
