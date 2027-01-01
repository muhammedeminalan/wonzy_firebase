import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/core/shared_calls.dart';

void main() {
  late SharedCalls<String, int> shared;
  late List<Completer<int>> calls;

  Future<int> call() {
    final answer = Completer<int>();
    calls.add(answer);
    return answer.future;
  }

  setUp(() {
    shared = SharedCalls();
    calls = [];
  });

  test('calls for one key at the same time are one', () async {
    final results = [shared.join('a', call), shared.join('a', call)];
    calls.single.complete(1);

    expect(await Future.wait(results), [1, 1]);
  });

  test('every key has its own', () async {
    final results = [shared.join('a', call), shared.join('b', call)];
    calls[0].complete(1);
    calls[1].complete(2);

    expect(await Future.wait(results), [1, 2]);
  });

  test('a call after the end is new', () async {
    final first = shared.join('a', call);
    calls[0].complete(1);
    await first;
    final second = shared.join('a', call);
    calls[1].complete(2);

    expect(await second, 2);
  });

  test('a failed call fails for everybody, and is not kept', () async {
    final results = [shared.join('a', call), shared.join('a', call)];
    final expectations = [
      for (final result in results) expectLater(result, throwsStateError),
    ];
    calls.single.completeError(StateError('no'));
    await Future.wait(expectations);

    final next = shared.join('a', call);
    calls[1].complete(2);
    expect(await next, 2);
  });

  test('after clear nobody joins an old call, which does not end '
      'the sharing of the new one', () async {
    final old = shared.join('a', call);
    shared.clear();
    final first = shared.join('a', call);
    calls[0].complete(1);
    expect(await old, 1);

    final second = shared.join('a', call);
    expect(calls, hasLength(2));
    calls[1].complete(2);
    expect(await Future.wait([first, second]), [2, 2]);
  });
}
