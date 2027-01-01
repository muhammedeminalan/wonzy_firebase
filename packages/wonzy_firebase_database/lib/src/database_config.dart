import 'package:meta/meta.dart';
import 'package:wonzy_firebase_database/src/database_error.dart';

/// Settings of a `WonzyDatabase`.
@immutable
final class DatabaseConfig {
  /// Creates the settings.
  const DatabaseConfig({
    this.readTimeout = const Duration(seconds: 10),
    this.writeTimeout = const Duration(seconds: 5),
    this.pageSize = 20,
    this.onUnexpectedError,
  });

  /// How long a read or a transaction waits for the server before it fails with
  /// [DatabaseErrorCode.timeout]. The SDK has no limit of its own.
  ///
  /// A stream that has nothing to show after this time says so once, and goes
  /// on: [DatabaseErrorCode.unavailable] when the device is offline,
  /// [DatabaseErrorCode.timeout] otherwise.
  final Duration readTimeout;

  /// How long a write waits for the server to confirm it.
  ///
  /// A write that takes longer is not a failure: it stays in the queue of the
  /// SDK, and its receipt says so.
  final Duration writeTimeout;

  /// The number of children on a page when the call does not say it.
  final int pageSize;

  /// Called for every error with [DatabaseError.isUnexpected], for example to
  /// send it to a crash reporting service. Whatever it throws is ignored.
  final void Function(DatabaseError error)? onUnexpectedError;
}

/// Throws an [ArgumentError] when [config] cannot work.
void checkDatabaseConfig(DatabaseConfig config) {
  void check(Object? value, String name, {required bool isValid}) {
    if (!isValid) throw ArgumentError.value(value, name, 'must be positive');
  }

  check(
    config.readTimeout,
    'readTimeout',
    isValid: config.readTimeout > Duration.zero,
  );
  check(
    config.writeTimeout,
    'writeTimeout',
    isValid: config.writeTimeout > Duration.zero,
  );
  check(config.pageSize, 'pageSize', isValid: config.pageSize > 0);
}
