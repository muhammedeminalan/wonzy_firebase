import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/core/retry_policy.dart';
import 'package:wonzy_firebase/src/firestore/fire_call.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/meta_fields.dart';

/// How a page finds out whether there is another one.
enum PageProbe {
  /// Asks for one document more than the limit and hides it.
  ///
  /// Always right. Costs one extra read for every page but the last.
  lookahead,

  /// Assumes that there is another page when this one is full.
  ///
  /// No extra read, but when the total is an exact multiple of the limit the
  /// last page is empty.
  optimistic,
}

/// Settings of a `WonzyFire`.
@immutable
final class FireConfig {
  /// Creates the settings.
  const FireConfig({
    this.metaFields = const MetaFields(),
    this.readTimeout = const Duration(seconds: 10),
    this.writeTimeout = const Duration(seconds: 5),
    this.retry = const RetryPolicy(),
    this.pageSize = 20,
    this.pageProbe = PageProbe.lookahead,
    this.onUnexpectedError,
    this.observer,
  });

  /// The names of the fields that are written automatically.
  final MetaFields metaFields;

  /// How long one attempt of a read, or a transaction, waits for the server.
  ///
  /// A read then asks the local cache once, for the same time at most. Without
  /// an answer there, it fails with [FirestoreErrorCode.timeout] and is not
  /// tried again.
  final Duration readTimeout;

  /// How long a write waits for the server to confirm it.
  ///
  /// A write that takes longer is not a failure: it stays in the queue of the
  /// SDK, and its receipt says so.
  final Duration writeTimeout;

  /// How reads are tried again on [FirestoreErrorCode.unavailable] and
  /// [FirestoreErrorCode.aborted].
  ///
  /// Writes are never repeated, because they could be applied twice. The SDK
  /// itself repeats the body of a transaction when a document changed
  /// meanwhile, whatever this policy says.
  final RetryPolicy retry;

  /// The number of documents on a page when the call does not say it.
  final int pageSize;

  /// How pages find out whether there is another one.
  final PageProbe pageProbe;

  /// Called for every error with [FirestoreError.isUnexpected], for example to
  /// send it to a crash reporting service. Whatever it throws is ignored.
  final void Function(FirestoreError error)? onUnexpectedError;

  /// Called after every call of the SDK, for example to count reads.
  final FireObserver? observer;
}

/// Throws an [ArgumentError] when [config] cannot work.
///
/// Names of meta fields are checked by [MetaPayloads].
void checkFireConfig(FireConfig config) {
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
  check(
    config.retry.maxAttempts,
    'retry.maxAttempts',
    isValid: config.retry.maxAttempts > 0,
  );
}
