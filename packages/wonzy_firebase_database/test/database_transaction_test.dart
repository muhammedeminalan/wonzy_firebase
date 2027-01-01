import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

import 'support/database_stubs.dart';
import 'support/message.dart';

enum _Problem { soldOut }

void main() {
  late StubDatabase stub;
  late DatabaseValueRef<int> counter;

  setUp(() {
    stub = StubDatabase();
    counter = counterOf(stub.open());
  });

  int increment(int? count) => (count ?? 0) + 1;

  test('it returns what is stored', () async {
    stub.transactionValues = [7];
    final result = await counter.runTransaction(increment);
    expect(result.dataOrNull, 8);
    expect(stub.sent, ['transaction rooms/a/count 8']);
  });

  test('a whole number is an int, whatever the SDK makes of it', () async {
    stub.transactionValues = [7.0];
    expect((await counter.runTransaction(increment)).dataOrNull, 8);
    final half = DatabaseValueRef<double>(
      stub.open(),
      path: 'rooms/a/half',
      fromNode: (node) => (node.value as num).toDouble(),
      toValue: (half) => half,
    );
    expect((await half.runTransaction((_) => 2)).dataOrNull, 2.0);
  });

  test('null removes the value', () async {
    stub.transactionValues = [7];
    final result = await counter.runTransaction((_) => null);
    expect(result, isA<FireSuccess<int?, DatabaseError>>());
    expect(result.dataOrNull, isNull);
    expect(stub.sent, ['transaction rooms/a/count null']);
  });

  test('an abort writes nothing and brings its reason', () async {
    stub.transactionValues = [0];
    final result = await counter.runTransaction(
      (_) => throw const DatabaseAbort(_Problem.soldOut),
    );
    expect(result.errorOrNull?.code, DatabaseErrorCode.abortedByCaller);
    expect(result.errorOrNull?.reason, _Problem.soldOut);
    expect(result.errorOrNull?.path, 'rooms/a/count');
    expect(stub.sent, isEmpty);
  });

  test('an abort for a value that the device does not know asks the '
      'server', () async {
    stub.transactionValues = [null, 3];
    final seen = <int?>[];
    final result = await counter.runTransaction((count) {
      seen.add(count);
      if (count == null) throw const DatabaseAbort(_Problem.soldOut);
      return count - 1;
    });
    expect(seen, [null, 3]);
    expect(result.dataOrNull, 2);
  });

  test('an abort holds when the server has no value either', () async {
    final result = await counter.runTransaction((count) {
      if (count == null) throw const DatabaseAbort(_Problem.soldOut);
      return count - 1;
    });
    expect(result.errorOrNull?.reason, _Problem.soldOut);
    // The same as what is there, so nothing changes.
    expect(stub.sent, ['transaction rooms/a/count null']);
  });

  test('only the last run counts', () async {
    stub.transactionValues = [5, 0];
    final result = await counter.runTransaction((count) {
      if (count == 0) throw const DatabaseAbort(_Problem.soldOut);
      return count! - 1;
    });
    expect(result.errorOrNull?.code, DatabaseErrorCode.abortedByCaller);
  });

  test('a value that does not fit the model ends it', () async {
    stub.transactionValues = ['text'];
    final result = await counter.runTransaction(increment);
    expect(result.errorOrNull?.code, DatabaseErrorCode.parse);
    expect(result.errorOrNull?.path, 'rooms/a/count');
    expect(stub.sent, isEmpty);
  });

  test(
    'a body that fails, or returns what cannot be stored, ends it',
    () async {
      stub.transactionValues = [1];
      final failed = await counter.runTransaction(
        (_) => throw StateError('odd'),
      );
      expect(failed.errorOrNull?.code, DatabaseErrorCode.unknown);
      expect(failed.errorOrNull?.cause, isStateError);

      final place = DatabaseValueRef<Object>(
        stub.open(),
        path: 'rooms/a/count',
        fromNode: (node) => node.value,
        toValue: (value) => value,
      );
      final wrong = await place.runTransaction((_) => double.nan);
      expect(wrong.errorOrNull?.code, DatabaseErrorCode.invalidArgument);
      expect(stub.sent, isEmpty);
    },
  );

  for (final (code, message, expected) in [
    ('permission-denied', 'No.', DatabaseErrorCode.permissionDenied),
    ('unknown', 'set', DatabaseErrorCode.aborted),
    ('overridden-by-set', 'x', DatabaseErrorCode.aborted),
    ('unknown', 'disconnect', DatabaseErrorCode.disconnected),
  ]) {
    test('the SDK says $code "$message": ${expected.name}', () async {
      stub.onTransaction = () =>
          throw databaseException(code, message: message);
      final result = await counter.runTransaction(increment);
      expect(result.errorOrNull?.code, expected);
    });
  }

  test('a rejection wins over an abort that needed the server', () async {
    stub.onTransaction = () => throw databaseException('permission-denied');
    final result = await counter.runTransaction(
      (_) => throw const DatabaseAbort(_Problem.soldOut),
    );
    expect(result.errorOrNull?.code, DatabaseErrorCode.permissionDenied);
  });

  test('one that the SDK has stopped is not a success', () async {
    stub.stopsTransactions = true;
    final result = await counter.runTransaction(increment);
    expect(result.errorOrNull?.code, DatabaseErrorCode.aborted);
    expect(result.errorOrNull?.message, contains('SDK has stopped'));
    expect(result.errorOrNull?.path, 'rooms/a/count');
  });

  test('without an answer it times out', () {
    fakeAsync((async) {
      stub.onTransaction = () => Completer<void>().future;
      DatabaseResult<int?>? result;
      var runs = 0;
      unawaited(
        counter
            .runTransaction((count) {
              runs++;
              return increment(count);
            })
            .then((value) => result = value),
      );
      async.elapse(const Duration(milliseconds: 9900));
      expect(result, isNull);
      async.elapse(const Duration(milliseconds: 200));
      expect(result?.errorOrNull?.code, DatabaseErrorCode.timeout);

      // The SDK may ask again later. Nobody waits for it any more.
      expect(stub.lastHandler!(5).aborted, isTrue);
      expect(runs, 1);
    });
  });
}
