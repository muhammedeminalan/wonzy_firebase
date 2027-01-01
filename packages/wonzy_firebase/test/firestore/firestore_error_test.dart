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
    expect(
      '${const FirestoreError(FirestoreErrorCode.timeout)}',
      'FirestoreError(timeout)',
    );
    expect(
      '${const FirestoreError(FirestoreErrorCode.parse, path: 'clubs/a', reason: 1, message: 'bad')}',
      'FirestoreError(parse, path: clubs/a, reason: 1, message: bad)',
    );
    expect('${const TransactionAbort('full')}', 'TransactionAbort(full)');
  });
}
