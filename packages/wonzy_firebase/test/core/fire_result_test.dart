import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/core.dart';

import '../support/test_error.dart';

void main() {
  const error = TestError('offline');
  const FireResult<int, TestError> success = FireSuccess(1);
  const FireResult<int, TestError> failure = FireFailure(error);

  test('a switch without a default covers every case', () {
    String describe(FireResult<int, TestError> result) => switch (result) {
      FireSuccess(:final data) => 'data $data',
      FireFailure(:final error) => 'error ${error.message}',
    };

    expect(describe(success), 'data 1');
    expect(describe(failure), 'error offline');
  });

  test('isSuccess tells the cases apart', () {
    expect(success.isSuccess, isTrue);
    expect(failure.isSuccess, isFalse);
  });

  test('dataOrNull is the data of a success and null for a failure', () {
    expect(success.dataOrNull, 1);
    expect(failure.dataOrNull, isNull);
  });

  test('errorOrNull is the error of a failure and null for a success', () {
    expect(success.errorOrNull, isNull);
    expect(failure.errorOrNull, same(error));
  });

  test('a success can hold null', () {
    const FireResult<int?, TestError> empty = FireSuccess(null);

    expect(empty.dataOrNull, isNull);
    expect(empty.isSuccess, isTrue);
  });

  test('results with equal contents are equal', () {
    final two = [1, 2].last;

    expect(
      FireSuccess<int, TestError>(two),
      const FireSuccess<int, TestError>(2),
    );
    expect(
      FireSuccess<int, TestError>(two).hashCode,
      const FireSuccess<int, TestError>(2).hashCode,
    );
    expect(FireFailure<int, TestError>([error].first), failure);
    expect(
      FireFailure<int, TestError>([error].first).hashCode,
      failure.hashCode,
    );
    expect(success, isNot(failure));
    expect(success, isNot(const FireSuccess<int, TestError>(2)));
  });

  test('toString shows the contents', () {
    expect('$success', 'FireSuccess(1)');
    expect('$failure', 'FireFailure(TestError(offline))');
  });
}
