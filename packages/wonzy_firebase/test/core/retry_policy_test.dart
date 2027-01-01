import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/core.dart';
import 'package:wonzy_firebase/src/core/retry_policy.dart' show runWithRetry;

import '../support/test_error.dart';

const _busy = TestError('busy');
const _broken = TestError('broken');

/// Runs [results] one after the other and returns the moments of the attempts
/// and the final result.
(List<Duration>, FireResult<int, TestError>?) _run(
  RetryPolicy policy,
  List<FireResult<int, TestError>> results,
) {
  final attempts = <Duration>[];
  FireResult<int, TestError>? last;
  fakeAsync((async) {
    runWithRetry<int, TestError>(
      policy,
      () async {
        attempts.add(async.elapsed);
        return results[attempts.length - 1];
      },
      isTransient: (error) => identical(error, _busy),
    ).then((result) => last = result).ignore();
    async.elapse(const Duration(minutes: 1));
  });
  return (attempts, last);
}

Duration _ms(int milliseconds) => Duration(milliseconds: milliseconds);

void main() {
  test('a success is not repeated', () {
    final (attempts, result) = _run(const RetryPolicy(), const [
      FireSuccess(1),
    ]);

    expect(attempts, [Duration.zero]);
    expect(result, const FireSuccess<int, TestError>(1));
  });

  test('a transient failure is repeated after the delays', () {
    final (attempts, result) = _run(const RetryPolicy(), const [
      FireFailure(_busy),
      FireFailure(_busy),
      FireSuccess(1),
    ]);

    expect(attempts, [Duration.zero, _ms(250), _ms(750)]);
    expect(result, const FireSuccess<int, TestError>(1));
  });

  test('the last failure is returned when the attempts are used up', () {
    final (attempts, result) = _run(const RetryPolicy(maxAttempts: 2), const [
      FireFailure(_busy),
      FireFailure(_busy),
    ]);

    expect(attempts, [Duration.zero, _ms(250)]);
    expect(result, const FireFailure<int, TestError>(_busy));
  });

  test('any other failure is returned at once', () {
    final (attempts, result) = _run(const RetryPolicy(), const [
      FireFailure(_broken),
    ]);

    expect(attempts, [Duration.zero]);
    expect(result, const FireFailure<int, TestError>(_broken));
  });

  test('the last delay repeats when there are more attempts', () {
    final (attempts, _) = _run(
      RetryPolicy(maxAttempts: 4, delays: [_ms(10), _ms(20)]),
      const [
        FireFailure(_busy),
        FireFailure(_busy),
        FireFailure(_busy),
        FireSuccess(1),
      ],
    );

    expect(attempts, [Duration.zero, _ms(10), _ms(30), _ms(50)]);
  });

  test('without delays the next attempt follows at once', () {
    final (attempts, _) = _run(
      const RetryPolicy(maxAttempts: 2, delays: []),
      const [FireFailure(_busy), FireSuccess(1)],
    );

    expect(attempts, [Duration.zero, Duration.zero]);
  });

  test('none tries once', () {
    final (attempts, result) = _run(RetryPolicy.none, const [
      FireFailure(_busy),
    ]);

    expect(attempts, [Duration.zero]);
    expect(result, const FireFailure<int, TestError>(_busy));
  });
}
