import 'package:meta/meta.dart';
import 'package:wonzy_firebase_database/src/database_error.dart';

/// What a write returns when nothing is wrong with it so far.
@immutable
final class DatabaseReceipt {
  /// Creates a receipt, for example to return it from a fake in a test.
  const DatabaseReceipt({required this.isConfirmed, required this.settled});

  /// Whether the server has applied the write.
  ///
  /// When it is `false`, the server has not answered yet, usually because the
  /// device is offline. Streams of this device show the write already, and the
  /// SDK sends it as soon as it can. Do not repeat it: a `push` would add a
  /// second child.
  final bool isConfirmed;

  /// The final answer of the server. Never completes with an error.
  ///
  /// A queued write can still be rejected, for example by Security Rules. The
  /// SDK then undoes it on this device, and this future returns the failure.
  ///
  /// It stays pending for as long as the device is offline. **When the app is
  /// closed before that, the write is lost**, because the Realtime Database
  /// keeps its queue in memory. Only with
  /// `FirebaseDatabase.setPersistenceEnabled(true)`, on Android and Apple
  /// platforms, it is sent after the next start. Nobody hears the answer then.
  final Future<DatabaseResult<void>> settled;

  @override
  String toString() =>
      'DatabaseReceipt(${isConfirmed ? 'confirmed' : 'queued'})';
}

/// What a write returns that adds a child with a new key.
final class PushReceipt extends DatabaseReceipt {
  /// Creates a receipt, for example to return it from a fake in a test.
  const PushReceipt({
    required this.key,
    required super.isConfirmed,
    required super.settled,
  });

  /// The key of the new child. It is valid for a queued write too.
  final String key;

  @override
  String toString() =>
      'PushReceipt($key, ${isConfirmed ? 'confirmed' : 'queued'})';
}
