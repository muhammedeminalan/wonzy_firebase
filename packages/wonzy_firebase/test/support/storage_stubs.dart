import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// An error as the SDK throws it.
FirebaseException storageException(String code, {String? message}) =>
    FirebaseException(plugin: 'firebase_storage', code: code, message: message);

/// Hands out one [StubReference] per path.
final class StubStorage extends Fake implements FirebaseStorage {
  StubStorage({this.bucket = 'bucket'});

  @override
  String bucket;

  /// The references that were asked for, by path.
  final references = <String, StubReference>{};

  /// Thrown by [ref], as the web does for a URL that it cannot parse.
  Object? refError;

  /// The reference to [path], to prepare its answers.
  StubReference at(String path) =>
      references.putIfAbsent(path, () => StubReference(path));

  /// The only upload.
  StubUpload get upload =>
      references.values.expand((reference) => reference.uploads).single;

  /// The limits of the upload, the download and the other operations.
  final retryTimes = <Duration>[];

  @override
  void setMaxUploadRetryTime(Duration time) => retryTimes.add(time);

  @override
  void setMaxDownloadRetryTime(Duration time) => retryTimes.add(time);

  @override
  void setMaxOperationRetryTime(Duration time) => retryTimes.add(time);

  @override
  Reference ref([String? path]) {
    if (refError case final error?) Error.throwWithStackTrace(error, _stack);
    return references.putIfAbsent(
      path ?? '/',
      () => StubReference(path ?? '/'),
    );
  }
}

final _stack = StackTrace.fromString('the stack of the SDK');

/// A reference that records its uploads and gives prepared answers.
final class StubReference extends Fake implements Reference {
  StubReference(this.fullPath);

  @override
  final String fullPath;

  /// The uploads, in the order of their start.
  final uploads = <StubUpload>[];

  @override
  UploadTask putData(Uint8List data, [SettableMetadata? metadata]) =>
      _start(StubUpload(data: data, metadata: metadata));

  @override
  UploadTask putFile(File file, [SettableMetadata? metadata]) =>
      _start(StubUpload(file: file, metadata: metadata));

  /// The answer to `getDownloadURL`.
  Future<String> Function() onGetDownloadUrl = _noAnswer;

  @override
  Future<String> getDownloadURL() => onGetDownloadUrl();

  /// The answer to `getData`.
  Future<Uint8List?> Function(int maxSize) onGetData = (_) => _noAnswer();

  @override
  Future<Uint8List?> getData([int maxSize = 10485760]) => onGetData(maxSize);

  /// The answer to `getMetadata`.
  Future<FullMetadata> Function() onGetMetadata = _noAnswer;

  @override
  Future<FullMetadata> getMetadata() => onGetMetadata();

  /// The answer to `delete`.
  Future<void> Function() onDelete = _noAnswer;

  @override
  Future<void> delete() => onDelete();

  /// The answer to `list`.
  Future<ListResult> Function(ListOptions? options) onList = (_) => _noAnswer();

  @override
  Future<ListResult> list([ListOptions? options]) => onList(options);

  static Future<Never> _noAnswer() => throw UnimplementedError('no answer');

  UploadTask _start(StubUpload upload) {
    uploads.add(upload);
    return _StubUploadTask(upload);
  }
}

/// A page of paths.
final class StubListResult extends Fake implements ListResult {
  StubListResult({
    List<String> files = const [],
    List<String> folders = const [],
    this.nextPageToken,
  }) : items = [for (final path in files) StubReference(path)],
       prefixes = [for (final path in folders) StubReference(path)];

  @override
  final List<Reference> items;

  @override
  final List<Reference> prefixes;

  @override
  final String? nextPageToken;
}

/// Metadata with the keys of the platform channel, for example `size` and
/// `creationTimeMillis`.
final class StubFullMetadata extends FullMetadata {
  StubFullMetadata(super._metadata);
}

/// A snapshot of an upload.
final class StubTaskSnapshot extends Fake implements TaskSnapshot {
  StubTaskSnapshot(
    this.state, {
    this.bytesTransferred = 0,
    this.totalBytes = 0,
  });

  @override
  final TaskState state;

  @override
  final int bytesTransferred;

  @override
  final int totalBytes;
}

/// An upload that a test drives.
///
/// The stream behaves like `MethodChannelTask` in
/// firebase_storage_platform_interface 6.1.1: a broadcast stream that sends
/// every event at once, and is done after the outcome.
final class StubUpload {
  StubUpload({this.data, this.file, this.metadata});

  /// What `putData` got.
  final Uint8List? data;

  /// What `putFile` got.
  final File? file;

  /// What both got.
  final SettableMetadata? metadata;

  final _events = StreamController<TaskSnapshot>.broadcast(sync: true);

  /// What `snapshot` says about the state.
  TaskState snapshotState = TaskState.running;

  /// The answers of the SDK to `pause`, `resume` and `cancel`.
  Future<bool> Function() onPause = () async => true;
  Future<bool> Function() onResume = () async => true;
  Future<bool> Function() onCancel = () async => true;

  /// What the SDK was asked to do, in this order.
  final requests = <String>[];

  /// Whether anybody still listens to the SDK.
  bool get hasListener => _events.hasListener;

  /// Sends a snapshot and leaves the stream open.
  void send(TaskState state, [int bytesTransferred = 0, int totalBytes = 0]) =>
      _events.add(
        StubTaskSnapshot(
          state,
          bytesTransferred: bytesTransferred,
          totalBytes: totalBytes,
        ),
      );

  /// Sends progress.
  void progress(int bytesTransferred, int totalBytes) =>
      send(TaskState.running, bytesTransferred, totalBytes);

  /// Ends the upload well.
  void succeed({int totalBytes = 0}) {
    send(TaskState.success, totalBytes, totalBytes);
    end();
  }

  /// Ends the upload with an error of the stream.
  void fail(Object error) {
    sendError(error);
    end();
  }

  /// Sends an error and leaves the stream open.
  void sendError(Object error) => _events.addError(error, _stack);

  /// Ends the stream.
  void end() => unawaited(_events.close());
}

/// What the SDK returns. Not part of [StubUpload], because a task is a future
/// and a test would await it by accident.
final class _StubUploadTask extends Fake implements UploadTask {
  _StubUploadTask(this._upload);

  final StubUpload _upload;

  @override
  Stream<TaskSnapshot> get snapshotEvents => _upload._events.stream;

  @override
  TaskSnapshot get snapshot => StubTaskSnapshot(_upload.snapshotState);

  @override
  Future<bool> pause() => _ask('pause', _upload.onPause);

  @override
  Future<bool> resume() => _ask('resume', _upload.onResume);

  @override
  Future<bool> cancel() => _ask('cancel', _upload.onCancel);

  Future<bool> _ask(String request, Future<bool> Function() answer) {
    _upload.requests.add(request);
    return answer();
  }
}
