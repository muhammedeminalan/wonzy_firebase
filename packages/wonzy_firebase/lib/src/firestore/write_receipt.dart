import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';

/// How far a write got before the call returned.
enum WriteStatus {
  /// The server has applied the write.
  confirmed,

  /// The server has not answered yet, usually because the device is offline.
  ///
  /// The write is visible on this device already, and the SDK sends it as soon
  /// as it can. Do not repeat it: it could be applied twice.
  queued,
}

/// What a write returns when nothing is wrong with it so far.
@immutable
final class WriteReceipt {
  /// Creates a receipt, for example to return it from a fake in a test.
  const WriteReceipt({required this.status, required this.settled});

  /// Whether the server has confirmed the write.
  final WriteStatus status;

  /// The final answer of the server. Never completes with an error.
  ///
  /// A queued write can still be rejected, for example by Security Rules. The
  /// SDK then undoes it on this device, and this future returns the failure.
  ///
  /// It stays pending for as long as the device is offline. When the app is
  /// closed before that, nobody hears the answer. The write itself is then sent
  /// on the next start if the local persistence of Firestore is on, which is
  /// the default on Android and Apple platforms, but not on the web. Without
  /// persistence it is lost.
  final Future<FirestoreResult<void>> settled;

  /// Whether [status] is [WriteStatus.confirmed].
  bool get isConfirmed => status == WriteStatus.confirmed;

  @override
  String toString() => 'WriteReceipt(${status.name})';
}

/// What a write to every document of a query returns.
final class BulkReceipt extends WriteReceipt {
  /// Creates a receipt, for example to return it from a fake in a test.
  const BulkReceipt({
    required this.count,
    required super.status,
    required super.settled,
  });

  /// How many documents were written, or are queued.
  final int count;

  @override
  String toString() => 'BulkReceipt($count, ${status.name})';
}

/// What a write returns that creates a document with a new id.
final class AddReceipt extends WriteReceipt {
  /// Creates a receipt, for example to return it from a fake in a test.
  const AddReceipt({
    required this.id,
    required super.status,
    required super.settled,
  });

  /// The id of the new document. It is valid for a queued write too.
  final String id;

  @override
  String toString() => 'AddReceipt($id, ${status.name})';
}
