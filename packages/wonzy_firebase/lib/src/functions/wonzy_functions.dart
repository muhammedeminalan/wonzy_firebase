import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/functions/functions_config.dart';
import 'package:wonzy_firebase/src/functions/functions_error.dart';
import 'package:wonzy_firebase/src/functions/functions_error_mapper.dart';
import 'package:wonzy_firebase/src/functions/json_values.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// Callable Cloud Functions with typed requests, answers and errors.
///
/// ```dart
/// final functions = WonzyFunctions(
///   FirebaseFunctions.instanceFor(region: 'europe-west1'),
/// );
/// final joinClub = functions.callable<String, int>(
///   'joinClub',
///   encode: (clubId) => {'clubId': clubId},
///   decode: (answer) => (answer! as num).toInt(),
/// );
///
/// final result = await joinClub('chess');
/// ```
///
/// Works on Android, iOS, macOS and the web. The plugin has nothing for Windows
/// and Linux: every call fails there with [FunctionsErrorCode.unknown].
final class WonzyFunctions {
  /// Wraps [nativeFunctions]. Create one for each region and share it.
  ///
  /// The region is the one of [nativeFunctions], and `us-central1` for
  /// `FirebaseFunctions.instance`. In a wrong region there is no function:
  /// [FunctionsErrorCode.notFound] on phones, and
  /// [FunctionsErrorCode.unavailable] on the web.
  ///
  /// Throws an [ArgumentError] when [config] cannot work.
  WonzyFunctions(
    this.nativeFunctions, {
    FunctionsConfig config = const FunctionsConfig(),
  }) : _config = config {
    checkFunctionsTimeout(config.timeout);
  }

  /// The instance of the SDK, for what this package does not cover, such as
  /// functions that stream their answer.
  ///
  /// Its calls throw a [FirebaseFunctionsException] instead of returning a
  /// failure.
  final FirebaseFunctions nativeFunctions;

  final FunctionsConfig _config;

  /// The callable function with this [name].
  ///
  /// [encode] makes JSON of the request: `null`, [bool], a finite [num],
  /// [String], a [List], a [Map] with [String] keys, or an object with a
  /// `toJson` method. Anything else, such as a [DateTime], is a failure with
  /// [FunctionsErrorCode.invalidArgument]. Send bytes as base64: a list of them
  /// becomes a much longer list of numbers.
  ///
  /// [decode] gets JSON too. When it throws, the call fails with
  /// [FunctionsErrorCode.parse]. Read numbers as [num]: a whole number arrives
  /// as an [int] on phones, and can be a [double] on the web.
  ///
  /// [timeout] replaces [FunctionsConfig.timeout] for this function. It ends
  /// the waiting, not the function: give the function itself a limit on the
  /// server.
  ///
  /// Set [limitedUseAppCheckToken] for a function with `consumeAppCheckToken`,
  /// which has to refuse a token when `request.app.alreadyConsumed` is true.
  /// Every call then asks App Check for a new one, which takes time and uses up
  /// its quota. Without it, the token of App Check is sent as well, if the app
  /// uses App Check.
  ///
  /// Throws an [ArgumentError] for an empty [name] and for a [timeout] that is
  /// not positive.
  FireCallable<In, Out> callable<In, Out>(
    String name, {
    required Object? Function(In request) encode,
    required Out Function(Object? answer) decode,
    Duration? timeout,
    bool limitedUseAppCheckToken = false,
  }) {
    if (name.isEmpty) throw ArgumentError.value(name, 'name', 'is empty');
    return FireCallable._(
      name,
      _config,
      (options) => nativeFunctions.httpsCallable(name, options: options),
      encode,
      decode,
      timeout: timeout ?? _config.timeout,
      limitedUseAppCheckToken: limitedUseAppCheckToken,
    );
  }

  /// The callable function at the address [uri], for example behind a domain of
  /// yours or in another project. Otherwise like [callable].
  ///
  /// The region and the emulator of [nativeFunctions] do not count here.
  ///
  /// The id token of the user and the App Check token go to this address. Write
  /// it into your app, and never take it from a link or a document. Use
  /// `https`: with `http` anybody on the way can read them. Apple platforms
  /// refuse that with [FunctionsErrorCode.unauthenticated], unless the address
  /// is this device.
  ///
  /// Throws an [ArgumentError] when [uri] is not a complete web address.
  FireCallable<In, Out> callableFromUri<In, Out>(
    Uri uri, {
    required Object? Function(In request) encode,
    required Out Function(Object? answer) decode,
    Duration? timeout,
    bool limitedUseAppCheckToken = false,
  }) {
    if (!(uri.isScheme('https') || uri.isScheme('http')) || uri.host.isEmpty) {
      throw ArgumentError.value(uri, 'uri', 'is not a complete web address');
    }
    return FireCallable._(
      // Without the query and the user info, which can be secrets: the name is
      // in every error.
      '${uri.origin}${uri.path}',
      _config,
      (options) => nativeFunctions.httpsCallableFromUri(uri, options: options),
      encode,
      decode,
      timeout: timeout ?? _config.timeout,
      limitedUseAppCheckToken: limitedUseAppCheckToken,
    );
  }
}

/// A callable function with a typed request and a typed answer.
///
/// [WonzyFunctions.callable] creates one. Keep it, and call it like a method:
///
/// ```dart
/// final result = await joinClub('chess');
/// ```
final class FireCallable<In, Out> {
  FireCallable._(
    this.name,
    this._config,
    this._open,
    this._encode,
    this._decode, {
    required this.timeout,
    required bool limitedUseAppCheckToken,
  }) : _limitedUseAppCheckToken = limitedUseAppCheckToken {
    checkFunctionsTimeout(timeout);
  }

  /// The name of the function, or its address without the query.
  final String name;

  /// How long a call waits for the answer.
  final Duration timeout;

  final FunctionsConfig _config;
  final HttpsCallable Function(HttpsCallableOptions options) _open;
  final Object? Function(In request) _encode;
  final Out Function(Object? answer) _decode;
  final bool _limitedUseAppCheckToken;

  /// Calls the function with [request].
  ///
  /// Never throws. A failure has the code that the function chose, or one that
  /// [FunctionsErrorCode] explains. Needs the network: nothing is queued, and
  /// offline it fails with [FunctionsErrorCode.unavailable].
  ///
  /// This package never repeats a call, because a function can have side
  /// effects: after [FunctionsErrorCode.unavailable] and
  /// [FunctionsErrorCode.deadlineExceeded] nobody knows whether it ran. Each
  /// request that reaches the function costs an invocation.
  @useResult
  Future<FunctionsResult<Out>> call(In request) async {
    final Object? data;
    try {
      data = toPlainJson(_encode(request));
    } on Object catch (error, stackTrace) {
      return _failure(
        FunctionsError(
          FunctionsErrorCode.invalidArgument,
          function: name,
          message: describeEncodeError(error),
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }

    final Object? answer;
    try {
      // Opened at every call: the SDK reads the address of the emulator then.
      final function = _open(
        HttpsCallableOptions(
          timeout: timeout,
          limitedUseAppCheckToken: _limitedUseAppCheckToken,
        ),
      );
      final result = await function.call<Object?>(data).timeout(timeout);
      answer = result.data;
    } on Object catch (error, stackTrace) {
      return _failure(toFunctionsError(error, stackTrace, function: name));
    }

    try {
      return FireSuccess(_decode(answer));
    } on Object catch (error, stackTrace) {
      return _failure(
        FunctionsError(
          FunctionsErrorCode.parse,
          function: name,
          message: 'decode threw ${describeError(error)}',
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  FunctionsResult<Out> _failure(FunctionsError error) {
    final listener = _config.onUnexpectedError;
    if (listener != null && error.isUnexpected) {
      // A zone, because the listener may be async and fail later.
      runZonedGuarded(() => listener(error), (_, _) {});
    }
    return FireFailure(error);
  }
}
