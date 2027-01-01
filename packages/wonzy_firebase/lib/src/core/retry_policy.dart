import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/core/fire_error.dart';
import 'package:wonzy_firebase/src/core/fire_result.dart';

/// How often to try again after a failure that may pass by itself.
@immutable
final class RetryPolicy {
  /// Tries [maxAttempts] times in total and waits [delays] in between.
  const RetryPolicy({
    this.maxAttempts = 3,
    this.delays = const [
      Duration(milliseconds: 250),
      Duration(milliseconds: 500),
    ],
  });

  /// Tries once.
  static const none = RetryPolicy(maxAttempts: 1, delays: []);

  /// The number of attempts, the first one included. At least 1.
  final int maxAttempts;

  /// The wait after each failed attempt. The last one repeats when there are
  /// more attempts than delays.
  final List<Duration> delays;
}

/// Runs [action] until it succeeds, [isTransient] says that trying again is
/// pointless, or the attempts of [policy] are used up.
Future<FireResult<T, E>> runWithRetry<T, E extends FireError>(
  RetryPolicy policy,
  Future<FireResult<T, E>> Function() action, {
  required bool Function(E error) isTransient,
}) async {
  for (var attempt = 1; ; attempt++) {
    final result = await action();
    final error = result.errorOrNull;
    if (error == null || attempt >= policy.maxAttempts || !isTransient(error)) {
      return result;
    }
    final delays = policy.delays;
    if (delays.isNotEmpty) {
      await Future<void>.delayed(
        delays[attempt <= delays.length ? attempt - 1 : delays.length - 1],
      );
    }
  }
}
