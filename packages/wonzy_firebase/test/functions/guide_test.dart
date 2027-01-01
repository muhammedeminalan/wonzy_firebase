// The code of doc/functions.md, compiled and run.
//
// The examples show the call, and leave out what to do with its result.
// ignore_for_file: unused_result

import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/functions.dart';

import '../support/functions_stubs.dart';
import '../support/snippets.dart';

const _guide = 'doc/functions.md';

String textOf(FunctionsError error) => switch (error.code) {
  FunctionsErrorCode.unavailable ||
  FunctionsErrorCode.deadlineExceeded => 'You seem to be offline.',
  FunctionsErrorCode.unauthenticated => 'Please sign in again.',
  FunctionsErrorCode.permissionDenied => 'You are not allowed to do that.',
  FunctionsErrorCode.failedPrecondition => switch (error.details) {
    {'limit': final num limit} => 'This club has room for $limit members.',
    _ => 'That is not possible right now.',
  },
  _ => 'Something went wrong. Please try again.',
};

void main() {
  late StubFunctionsPlatform server;
  late WonzyFunctions functions;

  setUp(() {
    server = StubFunctionsPlatform();
    functions = WonzyFunctions(server.sdk());
  });

  test('every block is in this file', () {
    expectSnippets(_guide, sources: ['test/functions/guide_test.dart']);
  });

  test('every code is in the guide', () {
    for (final code in FunctionsErrorCode.values) {
      expectText(_guide, '`${code.name}`');
    }
  });

  test('the table says which codes are unexpected', () {
    for (final code in FunctionsErrorCode.values) {
      final row = RegExp('\\| `${code.name}` \\|.*\\|(.*)\\|\n');
      final text = row.firstMatch(File(_guide).readAsStringSync())?[1]?.trim();
      if (text == null) continue;
      expect(
        text == 'yes',
        FunctionsError(code).isUnexpected,
        reason: code.name,
      );
    }
  });

  test('the code that needs an app gets as far as asking for it', () {
    void report(FunctionsError error, StackTrace? stackTrace) {}
    final asksForAnApp = throwsA(isA<FirebaseException>());

    expect(() {
      final functions = WonzyFunctions(
        FirebaseFunctions.instanceFor(region: 'europe-west1'),
      );
      return functions;
    }, asksForAnApp);
    expect(() {
      final reporting = WonzyFunctions(
        FirebaseFunctions.instanceFor(region: 'europe-west1'),
        config: FunctionsConfig(
          onUnexpectedError: (error) => report(error, error.stackTrace),
        ),
      );
      return reporting;
    }, asksForAnApp);
  });

  test('joins a club', () async {
    server.onCall = () async => {'place': 12};

    final joinClub = functions.callable<String, int>(
      'joinClub',
      encode: (clubId) => {'clubId': clubId},
      decode: (answer) {
        final json = answer! as Map<String, Object?>;
        return (json['place']! as num).toInt();
      },
    );

    final result = await joinClub('chess');

    expect(result.dataOrNull, 12);
  });

  test('has a text for every failure', () {
    for (final code in FunctionsErrorCode.values) {
      expect(textOf(FunctionsError(code)), isNotEmpty);
    }
    expect(
      textOf(
        const FunctionsError(
          FunctionsErrorCode.failedPrecondition,
          details: {'limit': 30},
        ),
      ),
      'This club has room for 30 members.',
    );
  });

  test('calls a function without a request', () async {
    final leaveAll = functions.callable<void, void>(
      'leaveAllClubs',
      encode: (_) => null,
      decode: (_) {},
    );
    await leaveAll(null);

    expect(server.sent.single.name, 'leaveAllClubs');
  });

  test('gives a slow function more time', () async {
    server.onCall = () async => 'report.pdf';

    final createReport = functions.callable<int, String>(
      'createReport',
      encode: (year) => {'year': year},
      decode: (answer) => answer! as String,
      timeout: const Duration(minutes: 5),
    );

    expect((await createReport(2027)).dataOrNull, 'report.pdf');
    expect(server.sent.single.timeout, const Duration(minutes: 5));
  });

  test('calls again with the same id', () async {
    const orderId = 'order-1';
    final placeOrder = functions.callable<({String id, String item}), void>(
      'placeOrder',
      encode: (order) => {'id': order.id, 'item': order.item},
      decode: (_) {},
    );
    server.onCall = () async {
      if (server.sent.length == 1) throw StubFunctionsException('unavailable');
      return null;
    };

    var order = await placeOrder((id: orderId, item: 'book'));
    if (order.errorOrNull?.code == FunctionsErrorCode.unavailable) {
      order = await placeOrder((id: orderId, item: 'book'));
    }

    expect(order.isSuccess, isTrue);
    expect(server.sent.map((call) => (call.data! as Map)['id']), [
      orderId,
      orderId,
    ]);
  });

  test('calls an address', () async {
    server.onCall = () async => 'Keep it simple.';

    final quote = functions.callableFromUri<void, String>(
      Uri.parse('https://api.example.com/quote'),
      encode: (_) => null,
      decode: (answer) => answer! as String,
    );

    expect((await quote(null)).dataOrNull, 'Keep it simple.');
  });

  test('uses the emulator', () async {
    functions.nativeFunctions.useFunctionsEmulator('localhost', 5001);

    await functions.callable<void, void>(
      'ping',
      encode: (_) => null,
      decode: (_) {},
    )(null);

    expect(server.sent.single.emulator, endsWith(':5001'));
  });
}
