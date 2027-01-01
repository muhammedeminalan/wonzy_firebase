// What was written shows in the next read.
// ignore_for_file: unused_result

import 'dart:async';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/functions.dart';

import '../support/functions_stubs.dart';

Object? _asIs(Object? value) => value;

class _Model {
  const _Model();

  Map<String, Object?> toJson() => {'id': 'chess'};
}

void main() {
  late StubFunctionsPlatform server;
  late WonzyFunctions functions;

  setUp(() {
    server = StubFunctionsPlatform();
    functions = WonzyFunctions(server.sdk(region: 'europe-west1'));
  });

  FireCallable<Object?, Object?> echo({Duration? timeout}) => functions
      .callable('echo', encode: _asIs, decode: _asIs, timeout: timeout);

  group('a call', () {
    test('encodes the request and decodes the answer', () async {
      server.onCall = () async => {
        'place': 3,
        'names': ['Ada'],
      };
      final join = functions.callable<String, (int, List<Object?>)>(
        'joinClub',
        encode: (clubId) => {'clubId': clubId},
        decode: (answer) {
          final json = answer! as Map<String, Object?>;
          return (json['place']! as int, json['names']! as List<Object?>);
        },
      );

      final result = await join('chess');

      expect(result.dataOrNull?.$1, 3);
      expect(result.dataOrNull?.$2, ['Ada']);
      final call = server.sent.single;
      expect(call.name, 'joinClub');
      expect(call.uri, isNull);
      expect(call.region, 'europe-west1');
      expect(call.emulator, isNull);
      expect(call.data, {'clubId': 'chess'});
      expect(call.timeout, const Duration(seconds: 60));
      expect(call.limitedUseAppCheckToken, isFalse);
    });

    test('works without a request and without an answer', () async {
      final ping = functions.callable<void, void>(
        'ping',
        encode: (_) => null,
        decode: (_) {},
      );

      expect((await ping(null)).isSuccess, isTrue);
      expect(server.sent.single.data, isNull);
    });

    test('is not repeated when it fails', () async {
      for (final code in ['unavailable', 'deadline-exceeded', 'aborted']) {
        server.onCall = () async => throw StubFunctionsException(code);
        expect((await echo()(1)).isSuccess, isFalse);
      }

      expect(server.sent, hasLength(3));
    });

    test('asks App Check for a token of its own when it should', () async {
      final once = functions.callable<Object?, Object?>(
        'once',
        encode: _asIs,
        decode: _asIs,
        limitedUseAppCheckToken: true,
      );

      await once(null);

      expect(server.sent.single.limitedUseAppCheckToken, isTrue);
    });

    test('uses an emulator that is set later', () async {
      // The SDK prints something on Android.
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final function = echo();
      functions.nativeFunctions.useFunctionsEmulator('localhost', 5101);

      await function(1);

      expect(server.sent.single.emulator, 'http://localhost:5101');
    });
  });

  group('a request', () {
    test('arrives as plain JSON, also with bytes inside', () async {
      await echo()({
        'bytes': Uint8List.fromList([1, 2]),
        'nested': {
          'bytes': [
            Uint8List.fromList([3]),
          ],
        },
        'model': const _Model(),
        'numbers': [1, 2.5, null, true],
      });

      final data = server.sent.single.data! as Map<Object?, Object?>;
      expect(data, {
        'bytes': [1, 2],
        'nested': {
          'bytes': [
            [3],
          ],
        },
        'model': {'id': 'chess'},
        'numbers': [1, 2.5, null, true],
      });
      expect(data['bytes'], isNot(isA<TypedData>()));
      final nested = data['nested']! as Map<Object?, Object?>;
      expect((nested['bytes']! as List).single, isNot(isA<TypedData>()));
    });
  });

  group('a request that cannot be sent', () {
    test('fails before anything is sent when encode throws', () async {
      final cause = StateError('no session');
      final function = functions.callable<int, void>(
        'save',
        encode: (_) => throw cause,
        decode: (_) {},
      );

      final error = (await function(1)).errorOrNull!;

      expect(error.code, FunctionsErrorCode.invalidArgument);
      expect(error.function, 'save');
      expect(error.message, 'encode threw a StateError');
      expect(error.cause, same(cause));
      expect(error.stackTrace, isNotNull);
      expect(server.sent, isEmpty);
    });

    test('says what JSON does not have, without data of the user', () async {
      final cycle = <Object?>[];
      cycle.add(cycle);

      for (final (request, message) in [
        (
          {
            'since': {'ada@example.com': DateTime.utc(2027)},
          },
          'encode returned a DateTime, which JSON does not have',
        ),
        ([1, double.nan], 'encode returned a number that is not finite'),
        (double.infinity, 'encode returned a number that is not finite'),
        (
          {'ok': 1, 2: 'two'},
          'encode returned a map with a key that is not a String',
        ),
        (cycle, 'encode returned a value that contains itself'),
      ]) {
        final error = (await echo()(request)).errorOrNull!;

        expect(error.code, FunctionsErrorCode.invalidArgument);
        expect(error.message, message);
      }
      expect(server.sent, isEmpty);
    });

    test('never throws, also when a list checks its elements late', () async {
      final error = (await echo()({
        'ids': <Object?>['a', 1].cast<String>(),
      })).errorOrNull!;

      expect(error.code, FunctionsErrorCode.invalidArgument);
      expect(error.message, startsWith('encode threw a TypeError: '));
      expect(server.sent, isEmpty);
    });
  });

  group('an answer that decode cannot read', () {
    test('is a parse failure that says why', () async {
      server.onCall = () async => 'three';
      final function = functions.callable<void, int>(
        'count',
        encode: (_) => null,
        decode: (answer) => answer! as int,
      );

      final error = (await function(null)).errorOrNull!;

      expect(error.code, FunctionsErrorCode.parse);
      expect(error.function, 'count');
      expect(
        error.message,
        "decode threw a TypeError: type 'String' is not a subtype of type "
        "'int'",
      );
      expect(error.cause, isA<TypeError>());
      expect(error.stackTrace, isNotNull);
    });

    test('keeps data of the user out of the message', () async {
      final function = functions.callable<void, void>(
        'profile',
        encode: (_) => null,
        decode: (_) => throw const FormatException('bad', 'ada@example.com'),
      );

      final error = (await function(null)).errorOrNull!;

      expect(error.code, FunctionsErrorCode.parse);
      expect('$error', isNot(contains('ada@example.com')));
    });
  });

  group('the time limit', () {
    const justBefore = Duration(milliseconds: 1);

    FunctionsErrorCode? codeAfter(
      FireCallable<Object?, Object?> function,
      Duration wait,
    ) => fakeAsync((async) {
      server.onCall = () => Completer<Object?>().future;
      FunctionsResult<Object?>? result;
      unawaited(function(1).then((value) => result = value));
      async.elapse(wait);
      return result?.errorOrNull?.code;
    });

    test('comes from the config', () {
      const timeout = Duration(seconds: 5);
      functions = WonzyFunctions(
        server.sdk(),
        config: const FunctionsConfig(timeout: timeout),
      );

      expect(codeAfter(echo(), timeout - justBefore), isNull);
      expect(codeAfter(echo(), timeout), FunctionsErrorCode.deadlineExceeded);
      expect(server.sent.last.timeout, timeout);
    });

    test('can be another one for one function', () {
      const timeout = Duration(minutes: 9);
      final report = echo(timeout: timeout);

      expect(codeAfter(report, timeout - justBefore), isNull);
      expect(codeAfter(report, timeout), FunctionsErrorCode.deadlineExceeded);
      expect(server.sent.last.timeout, timeout);
      expect(report.timeout, timeout);
    });
  });

  group('callableFromUri', () {
    FireCallable<Object?, Object?> at(String address) => functions
        .callableFromUri(Uri.parse(address), encode: _asIs, decode: _asIs);

    test('calls the address', () async {
      server.onCall = () async => 'pong';
      final ping = at('https://api.example.com/ping');

      final result = await ping('ping');

      expect(result.dataOrNull, 'pong');
      expect(ping.name, 'https://api.example.com/ping');
      expect(server.sent.single.uri, Uri.parse('https://api.example.com/ping'));
      expect(server.sent.single.name, isNull);
      expect(server.sent.single.data, 'ping');
    });

    test('keeps secrets of the address out of the errors', () async {
      server.onCall = () async => throw StubFunctionsException('internal');
      final function = at('https://ada:pw@example.com:8443/x?key=secret#part');

      final error = (await function(1)).errorOrNull!;

      expect(error.function, 'https://example.com:8443/x');
      expect('${server.sent.single.uri}', contains('key=secret'));
    });

    test('has the time limit of the config', () async {
      functions = WonzyFunctions(
        server.sdk(),
        config: const FunctionsConfig(timeout: Duration(seconds: 5)),
      );

      await at('https://example.com')(1);

      expect(server.sent.single.timeout, const Duration(seconds: 5));
    });

    test('passes the options and the error on', () async {
      server.onCall = () async => throw StubFunctionsException('not-found');
      final function = functions.callableFromUri<Object?, Object?>(
        Uri.parse('http://localhost:5101/demo/ping'),
        encode: _asIs,
        decode: _asIs,
        timeout: const Duration(seconds: 1),
        limitedUseAppCheckToken: true,
      );

      final error = (await function(null)).errorOrNull!;

      expect(error.code, FunctionsErrorCode.notFound);
      expect(error.function, 'http://localhost:5101/demo/ping');
      expect(server.sent.single.timeout, const Duration(seconds: 1));
      expect(server.sent.single.limitedUseAppCheckToken, isTrue);
    });

    test('refuses what is not a complete web address', () {
      for (final address in ['ping', '/ping', 'ftp://example.com', 'https:']) {
        expect(() => at(address), throwsArgumentError, reason: address);
      }
    });
  });

  test('mistakes of the programmer are thrown at once', () {
    expect(
      () => functions.callable<int, int>('', encode: _asIs, decode: (_) => 1),
      throwsArgumentError,
    );
    expect(() => echo(timeout: Duration.zero), throwsArgumentError);
    expect(
      () => WonzyFunctions(
        server.sdk(),
        config: const FunctionsConfig(timeout: Duration(microseconds: 999)),
      ),
      throwsArgumentError,
    );
    expect(
      echo(timeout: const Duration(milliseconds: 1)).timeout,
      const Duration(milliseconds: 1),
    );
  });

  group('onUnexpectedError', () {
    test('gets unexpected errors only', () async {
      final reported = <FunctionsError>[];
      functions = WonzyFunctions(
        server.sdk(),
        config: FunctionsConfig(onUnexpectedError: reported.add),
      );

      server.onCall = () async => throw StubFunctionsException('not-found');
      await echo()(1);
      expect(reported, isEmpty);

      server.onCall = () async => throw StubFunctionsException('internal');
      final result = await echo()(1);
      expect(reported.single, same(result.errorOrNull));

      await echo()(double.nan);
      expect(reported, hasLength(2));
    });

    test('may throw, now or later', () async {
      server.onCall = () async => throw StubFunctionsException('internal');
      for (final listener in <void Function(FunctionsError)>[
        (_) => throw StateError('now'),
        (_) async => throw StateError('later'),
      ]) {
        functions = WonzyFunctions(
          server.sdk(),
          config: FunctionsConfig(onUnexpectedError: listener),
        );

        final result = await echo()(1);
        await pumpEventQueue();

        expect(result.errorOrNull?.code, FunctionsErrorCode.internal);
      }
    });
  });
}
