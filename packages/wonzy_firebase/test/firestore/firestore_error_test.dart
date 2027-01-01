import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

void main() {
  group('isUnexpected', () {
    const unexpected = {
      FirestoreErrorCode.invalidArgument,
      FirestoreErrorCode.failedPrecondition,
      FirestoreErrorCode.resourceExhausted,
      FirestoreErrorCode.unknown,
      FirestoreErrorCode.parse,
    };

    for (final code in FirestoreErrorCode.values) {
      test('is ${unexpected.contains(code)} for ${code.name}', () {
        expect(FirestoreError(code).isUnexpected, unexpected.contains(code));
      });
    }
  });

  test('toString shows what is known', () {
    const short = FirestoreError(FirestoreErrorCode.timeout);
    const long = FirestoreError(
      FirestoreErrorCode.parse,
      path: 'clubs/a',
      reason: 1,
      message: 'bad',
    );

    expect('$short', 'FirestoreError(timeout)');
    expect(
      '$long',
      'FirestoreError(parse, path: clubs/a, reason: 1, message: bad)',
    );
    expect('${const TransactionAbort('full')}', 'TransactionAbort(full)');
  });
}
