import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/storage/storage_error.dart';

/// A running upload.
///
/// It goes on when nobody listens, and ends when the app is closed.
abstract interface class StorageUpload {
  /// What the upload is doing now.
  StorageUploadState get state;

  /// The current [state] first, then every change until the upload has ended.
  ///
  /// Never emits an error: a failure is a [StorageUploadFailed]. The last event
  /// is the only one with [StorageUploadState.isFinal], and then the stream is
  /// done. Anyone may listen at any time, also after the end, and more than
  /// once. To stop listening does not stop the upload.
  Stream<StorageUploadState> get states;

  /// The outcome: the path of the new file, or why there is none.
  ///
  /// Never completes with an error. A cancelled upload is a failure with
  /// [StorageErrorCode.cancelled].
  Future<StorageResult<String>> get result;

  /// Stops sending until [resume] is called.
  ///
  /// Completes with `false` when the upload has ended or the SDK refuses. Do
  /// not conclude more from it: when the upload is paused already, Android says
  /// `false`, but iOS, macOS and the web say `true`. Look at the [state], which
  /// changes a little later.
  Future<bool> pause();

  /// Goes on after [pause], from where it stopped.
  ///
  /// Completes with `false` when the upload has ended or the SDK refuses. For
  /// an upload that is not paused, iOS and macOS still say `true`. After
  /// `true` the [state] of a paused upload is [StorageUploadRunning].
  Future<bool> resume();

  /// Stops the upload for good.
  ///
  /// Completes with whether the upload ended as [StorageUploadCancelled], and
  /// with `false` when it was faster or goes on. A cancelled upload can still
  /// leave the file on the server when its last byte had arrived already.
  Future<bool> cancel();
}

/// What a [StorageUpload] is doing. `switch` over it.
@immutable
sealed class StorageUploadState {
  const StorageUploadState({
    required this.bytesTransferred,
    required this.totalBytes,
  });

  /// How much has arrived at the server.
  final int bytesTransferred;

  /// The size of the file.
  final int totalBytes;

  /// The part that has arrived, from 0 to 1.
  double get fraction => totalBytes == 0 ? 0 : bytesTransferred / totalBytes;

  /// Whether the upload has ended. No other state follows.
  bool get isFinal;

  /// What a state holds besides the progress.
  Object? get _detail => null;

  @override
  bool operator ==(Object other) =>
      other is StorageUploadState &&
      other.runtimeType == runtimeType &&
      other.bytesTransferred == bytesTransferred &&
      other.totalBytes == totalBytes &&
      other._detail == _detail;

  @override
  int get hashCode =>
      Object.hash(runtimeType, bytesTransferred, totalBytes, _detail);

  @override
  String toString() {
    final name = switch (this) {
      StorageUploadRunning() => 'StorageUploadRunning',
      StorageUploadPaused() => 'StorageUploadPaused',
      StorageUploadSucceeded() => 'StorageUploadSucceeded',
      StorageUploadFailed() => 'StorageUploadFailed',
      StorageUploadCancelled() => 'StorageUploadCancelled',
    };
    final detail = _detail == null ? '' : ', $_detail';
    return '$name($bytesTransferred/$totalBytes$detail)';
  }
}

/// The upload is being sent, or the SDK waits for a connection to send it.
final class StorageUploadRunning extends StorageUploadState {
  /// Creates the state, for example for a fake in a test.
  const StorageUploadRunning({
    required super.bytesTransferred,
    required super.totalBytes,
  });

  @override
  bool get isFinal => false;
}

/// The upload waits for [StorageUpload.resume].
final class StorageUploadPaused extends StorageUploadState {
  /// Creates the state, for example for a fake in a test.
  const StorageUploadPaused({
    required super.bytesTransferred,
    required super.totalBytes,
  });

  @override
  bool get isFinal => false;
}

/// The file is on the server.
final class StorageUploadSucceeded extends StorageUploadState {
  /// Creates the state, for example for a fake in a test.
  const StorageUploadSucceeded({required this.path, required super.totalBytes})
    : super(bytesTransferred: totalBytes);

  /// Where the file is, for example to store it in a document.
  final String path;

  @override
  Object get _detail => path;

  @override
  double get fraction => 1;

  @override
  bool get isFinal => true;
}

/// The upload did not work.
final class StorageUploadFailed extends StorageUploadState {
  /// Creates the state, for example for a fake in a test.
  const StorageUploadFailed(
    this.error, {
    required super.bytesTransferred,
    required super.totalBytes,
  });

  /// Why it failed.
  final StorageError error;

  @override
  Object get _detail => error;

  @override
  bool get isFinal => true;
}

/// The upload was stopped, by [StorageUpload.cancel] or by the system.
final class StorageUploadCancelled extends StorageUploadState {
  /// Creates the state, for example for a fake in a test.
  const StorageUploadCancelled({
    required super.bytesTransferred,
    required super.totalBytes,
  });

  @override
  bool get isFinal => true;
}
