import 'dart:async';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:wonzy_firebase/src/storage/storage_error.dart';
import 'package:wonzy_firebase/src/storage/storage_error_mapper.dart';
import 'package:wonzy_firebase/src/storage/storage_upload.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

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
      _task = start();
      _events = _task.snapshotEvents.listen(
        _onSnapshot,
        onError: _onError,
        onDone: _onDone,
      );
    } on Object catch (error, stackTrace) {
      _onError(error, stackTrace);
    }
  }

  /// An upload of [totalBytes] bytes that failed before it could start. The
  /// size is 0 when nobody knows it.
  SdkUpload.rejected(StorageError error, {int totalBytes = 0})
    : _path = '',
      _state = StorageUploadRunning(
        bytesTransferred: 0,
        totalBytes: totalBytes,
      ) {
    _fail(error);
  }

  final String _path;
  // Only missing when the upload has failed at the start.
  late final UploadTask _task;
  StreamSubscription<TaskSnapshot>? _events;
  final _changes = StreamController<StorageUploadState>.broadcast();
  final _result = Completer<StorageResult<String>>();
  StorageUploadState _state;

  @override
  StorageUploadState get state => _state;

  // One object for ever: a StreamBuilder that gets another stream starts again.
  @override
  late final Stream<StorageUploadState> states = Stream.multi((listener) async {
    listener.add(_state);
    // After the end there is nothing to add, and this is done at once.
    await listener.addStream(_changes.stream);
    await listener.close();
  });

  @override
  Future<StorageResult<String>> get result => _result.future;

  @override
  Future<bool> pause() => _ask((task) => task.pause());

  @override
  Future<bool> resume() async {
    final isResumed = await _ask((task) => task.resume());
    // iOS and macOS send nothing for it until the next part has arrived.
    if (_state case StorageUploadPaused(
      :final bytesTransferred,
      :final totalBytes,
    ) when isResumed) {
      _change(
        StorageUploadRunning(
          bytesTransferred: bytesTransferred,
          totalBytes: totalBytes,
        ),
      );
    }
    return isResumed;
  }

  @override
  Future<bool> cancel() async {
    if (await _ask((task) => task.cancel())) {
      // iOS and macOS send no event when the upload was cancelled before the
      // plugin listened to it. Nothing would ever end their stream.
      _cancelled();
      unawaited(_events?.cancel());
    }
    return _state is StorageUploadCancelled;
  }

  /// Whether the SDK did [what] and the upload has not ended.
  ///
  /// After the end the SDK must not be asked: iOS says yes and then forgets
  /// how the upload ended.
  Future<bool> _ask(Future<bool> Function(UploadTask task) what) async {
    if (_state.isFinal) return false;
    try {
      return await what(_task) && !_state.isFinal;
    } on Object catch (_) {
      // On the web this is an upload that ended before the SDK could do it.
      return false;
    }
  }

  void _onSnapshot(TaskSnapshot snapshot) {
    final bytesTransferred = snapshot.bytesTransferred;
    final total = snapshot.totalBytes;
    final totalBytes = total > 0 ? total : _state.totalBytes;
    switch (snapshot.state) {
      case TaskState.running:
        _change(
          StorageUploadRunning(
            bytesTransferred: bytesTransferred,
            totalBytes: totalBytes,
          ),
        );
      case TaskState.paused:
        _change(
          StorageUploadPaused(
            bytesTransferred: bytesTransferred,
            totalBytes: totalBytes,
          ),
        );
      case TaskState.success:
        _change(StorageUploadSucceeded(path: _path, totalBytes: totalBytes));
      case TaskState.canceled:
        _cancelled();
      case TaskState.error:
        // The error itself follows.
        break;
    }
  }

  void _onError(Object error, StackTrace stackTrace) =>
      _fail(toStorageError(error, stackTrace));

  // Changes nothing after an outcome.
  void _onDone() {
    if (_task.snapshot.state == TaskState.canceled) return _cancelled();
    _fail(
      const StorageError(
        StorageErrorCode.unknown,
        message: 'The SDK ended the upload without an outcome.',
      ),
    );
  }

  void _cancelled() => _change(
    StorageUploadCancelled(
      bytesTransferred: _state.bytesTransferred,
      totalBytes: _state.totalBytes,
    ),
  );

  void _fail(StorageError error) {
    if (error.code == StorageErrorCode.cancelled) return _cancelled();
    _change(
      StorageUploadFailed(
        error,
        bytesTransferred: _state.bytesTransferred,
        totalBytes: _state.totalBytes,
      ),
    );
  }

  /// Everything goes through here, and nothing after a final state.
  void _change(StorageUploadState next) {
    if (_state.isFinal || next == _state) return;
    _state = next;
    _changes.add(next);
    switch (next) {
      case StorageUploadRunning() || StorageUploadPaused():
        return;
      case StorageUploadSucceeded(:final path):
        _result.complete(FireSuccess(path));
      case StorageUploadFailed(:final error):
        _result.complete(FireFailure(error));
      case StorageUploadCancelled():
        _result.complete(
          const FireFailure(StorageError(StorageErrorCode.cancelled)),
        );
    }
    unawaited(_changes.close());
  }
}
