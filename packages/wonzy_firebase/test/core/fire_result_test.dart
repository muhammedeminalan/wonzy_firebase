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

  test('fold calls the function of its case only', () {
    String describe(FireResult<int, TestError> result) => result.fold(
      onSuccess: (data) => 'data $data',
      onFailure: (error) => 'error ${error.message}',
    );

    expect(describe(success), 'data 1');
    expect(describe(failure), 'error offline');
  });

  test('map converts the data of a success', () {
    expect(
      success.map((data) => 'number $data'),
      const FireSuccess<String, TestError>('number 1'),
    );
  });

  test('map keeps the error of a failure and does not convert', () {
    final mapped = failure.map<String>((_) => fail('must not be called'));

    expect(mapped.errorOrNull, same(error));
  });

  test('flatMap continues a success with the next result', () {
    expect(
      success.flatMap<String>((data) => FireSuccess('number $data')),
      const FireSuccess<String, TestError>('number 1'),
    );
  });

  test('flatMap returns the failure of the next result', () {
    const other = TestError('other');

    final chained = success.flatMap<String>((_) => const FireFailure(other));

    expect(chained.errorOrNull, same(other));
  });

  test('flatMap keeps the error of a failure and does not continue', () {
    final chained = failure.flatMap<String>((_) => fail('must not be called'));

    expect(chained.errorOrNull, same(error));
  });

  test('flatMap works when the error type is widened', () {
    const FireResult<int, FireError> wideSuccess = success;
    const FireResult<int, FireError> wideFailure = failure;
    const other = _OtherError();

    final chained = wideSuccess.flatMap<int>((_) => const FireFailure(other));
    final kept = wideFailure.flatMap<int>((_) => const FireFailure(other));

    expect(chained.errorOrNull, same(other));
    expect(kept.errorOrNull, same(error));
  });

  test('equality does not depend on the side', () {
    const FireSuccess<num, TestError> wide = FireSuccess<num, TestError>(1);
    const FireSuccess<num, TestError> narrow = FireSuccess<int, TestError>(1);

    expect(wide == narrow, isFalse);
    expect(narrow == wide, isFalse);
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

final class _OtherError implements FireError {
  const _OtherError();

  @override
  String? get message => null;

  @override
  Object? get cause => null;

  @override
  StackTrace? get stackTrace => null;

  @override
  bool get isUnexpected => false;
}
