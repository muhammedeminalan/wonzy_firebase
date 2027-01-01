import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/storage.dart';

void main() {
  const error = StorageError(StorageErrorCode.unavailable);
  const running = StorageUploadRunning(bytesTransferred: 1, totalBytes: 4);
  const paused = StorageUploadPaused(bytesTransferred: 1, totalBytes: 4);
  const cancelled = StorageUploadCancelled(bytesTransferred: 1, totalBytes: 4);
  const succeeded = StorageUploadSucceeded(path: 'a', totalBytes: 4);
  const failed = StorageUploadFailed(error, bytesTransferred: 1, totalBytes: 4);

  test('fraction goes from 0 to 1', () {
    expect(
      const StorageUploadRunning(bytesTransferred: 0, totalBytes: 4).fraction,
      0,
    );
    expect(running.fraction, 0.25);
    expect(failed.fraction, 0.25);
    expect(succeeded.fraction, 1);
  });

  test('fraction of an empty file is 0 until it is uploaded', () {
    expect(
      const StorageUploadRunning(bytesTransferred: 0, totalBytes: 0).fraction,
      0,
    );
    expect(const StorageUploadSucceeded(path: 'a', totalBytes: 0).fraction, 1);
  });

  test('isFinal tells whether another state can follow', () {
    expect(running.isFinal, isFalse);
    expect(paused.isFinal, isFalse);
    expect(succeeded.isFinal, isTrue);
    expect(failed.isFinal, isTrue);
    expect(cancelled.isFinal, isTrue);
  });

  test('states are equal when everything in them is', () {
    // Not const: equal constants are the same object.
    // ignore_for_file: prefer_const_constructors
    final same = StorageUploadRunning(bytesTransferred: 1, totalBytes: 4);

    expect(same, running);
    expect(same.hashCode, running.hashCode);
    for (final other in <StorageUploadState>[
      StorageUploadRunning(bytesTransferred: 2, totalBytes: 4),
      StorageUploadRunning(bytesTransferred: 1, totalBytes: 5),
      paused,
      cancelled,
      failed,
    ]) {
      expect(other, isNot(running));
    }
    expect(StorageUploadSucceeded(path: 'a', totalBytes: 4), succeeded);
    expect(StorageUploadSucceeded(path: 'b', totalBytes: 4), isNot(succeeded));
  });

  test('toString shows the progress and the outcome', () {
    expect('$running', 'StorageUploadRunning(1/4)');
    expect('$paused', 'StorageUploadPaused(1/4)');
    expect('$cancelled', 'StorageUploadCancelled(1/4)');
    expect('$succeeded', 'StorageUploadSucceeded(4/4, a)');
    expect('$failed', 'StorageUploadFailed(1/4, StorageError(unavailable))');
  });
}
