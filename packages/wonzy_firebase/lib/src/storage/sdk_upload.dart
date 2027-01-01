import 'dart:async';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:wonzy_firebase/src/core/fire_result.dart';
import 'package:wonzy_firebase/src/storage/storage_error.dart';
import 'package:wonzy_firebase/src/storage/storage_error_mapper.dart';
import 'package:wonzy_firebase/src/storage/storage_upload.dart';

/// An upload that the SDK runs.
///
/// Listens to the task of the SDK from the start to the end. It has to: on
/// Windows an upload does not start before somebody listens, and before
/// firebase_storage 14.2.0 Android cancels one that loses its last listener.
final class SdkUpload implements StorageUpload {
  /// Starts to send a file of [totalBytes] bytes to [path] with [start].
  SdkUpload({
    required String path,
    required int totalBytes,
    required UploadTask Function() start,
  }) : _path = path,
       _state = StorageUploadRunning(
         bytesTransferred: 0,
         totalBytes: totalBytes,
       ) {
    try {
      start().snapshotEvents.listen(
        _onSnapshot,
        onError: _onError,
        onDone: _onDone,
      );
    } on Object catch (error, stackTrace) {
      _onError(error, stackTrace);
    }
  }

  /// An upload that failed before it could start.
  SdkUpload.rejected(StorageError error, {int totalBytes = 0})
    : _path = '',
      _state = StorageUploadRunning(
        bytesTransferred: 0,
        totalBytes: totalBytes,
      ) {
    _fail(error);
  }

  final String _path;
  final _changes = StreamController<StorageUploadState>.broadcast();
  final _result = Completer<StorageResult<String>>();
  StorageUploadState _state;

  @override
  StorageUploadState get state => _state;

  // One object for ever: a StreamBuilder that gets another stream starts again.
  @override
  late final Stream<StorageUploadState> states = Stream.multi((listener) {
    listener.add(_state);
    if (_state.isFinal) {
      unawaited(listener.close());
      return;
    }
    final changes = _changes.stream.listen(
      listener.add,
      onDone: listener.close,
    );
    listener.onCancel = changes.cancel;
  });

  @override
  Future<StorageResult<String>> get result => _result.future;

  void _onSnapshot(TaskSnapshot snapshot) {
    final total = snapshot.totalBytes;
    final totalBytes = total > 0 ? total : _state.totalBytes;
    switch (snapshot.state) {
      case TaskState.running:
        _change(
          StorageUploadRunning(
            bytesTransferred: snapshot.bytesTransferred,
            totalBytes: totalBytes,
          ),
        );
      case TaskState.success:
        _change(StorageUploadSucceeded(path: _path, totalBytes: totalBytes));
      // The SDK sends these as an error of the stream.
      case TaskState.canceled || TaskState.error:
      case TaskState.paused:
        break;
    }
  }

  void _onError(Object error, StackTrace stackTrace) =>
      _fail(toStorageError(error, stackTrace));

  void _onDone() {
    if (_state.isFinal) return;
    _fail(
      const StorageError(
        StorageErrorCode.unknown,
        message: 'The SDK ended the upload without an outcome.',
      ),
    );
  }

  void _fail(StorageError error) => _change(
    StorageUploadFailed(
      error,
      bytesTransferred: _state.bytesTransferred,
      totalBytes: _state.totalBytes,
    ),
  );

  /// Everything goes through here, and nothing after a final state.
  void _change(StorageUploadState next) {
    if (_state.isFinal) return;
    _state = next;
    _changes.add(next);
    switch (next) {
      case StorageUploadRunning():
        return;
      case StorageUploadSucceeded(:final path):
        _result.complete(FireSuccess(path));
      case StorageUploadFailed(:final error):
        _result.complete(FireFailure(error));
    }
    unawaited(_changes.close());
  }
}
