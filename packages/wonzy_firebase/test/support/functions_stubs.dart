import 'package:cloud_functions/cloud_functions.dart';
import 'package:cloud_functions_platform_interface/cloud_functions_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// An error as the plugin makes it. Its own constructor is protected.
class StubFunctionsException extends FirebaseFunctionsException {
  StubFunctionsException(
    String code, {
    super.message = 'message',
    super.details,
  }) : super(code: code);
}

/// One request that reached the native side.
typedef SentCall = ({
  String? name,
  Uri? uri,
  String region,
  String? emulator,
  Object? data,
  Duration timeout,
  bool limitedUseAppCheckToken,
});

/// Answers in the place of the native SDKs, below the Dart part of the plugin.
class StubFunctionsPlatform extends FirebaseFunctionsPlatform {
  StubFunctionsPlatform() : _root = null, super(null, 'us-central1');

  StubFunctionsPlatform._(this._root, FirebaseApp? app, String region)
    : super(app, region);

  final StubFunctionsPlatform? _root;
  static int _count = 0;

  /// What was sent, in order.
  final sent = <SentCall>[];

  /// The answer of the server.
  Future<Object?> Function() onCall = () async => null;

  /// Makes this the native side and returns an SDK that talks to it.
  FirebaseFunctions sdk({String? region}) {
    FirebaseFunctionsPlatform.instance = this;
    // The SDK keeps one instance per app, so each test needs its own.
    return FirebaseFunctions.instanceFor(
      app: StubApp('app${_count++}'),
      region: region,
    );
  }

  @override
  FirebaseFunctionsPlatform delegateFor({
    required String region,
    FirebaseApp? app,
  }) => StubFunctionsPlatform._(this, app, region);

  @override
  HttpsCallablePlatform httpsCallable(
    String? origin,
    String name,
    HttpsCallableOptions options,
  ) => _StubCallable(_root!, this, origin, name, options, null);

  @override
  HttpsCallablePlatform httpsCallableWithUri(
    String? origin,
    Uri uri,
    HttpsCallableOptions options,
  ) => _StubCallable(_root!, this, origin, null, options, uri);
}

/// An app that was never started. The SDK only asks for its name.
class StubApp extends Fake implements FirebaseApp {
  StubApp(this.name);

  @override
  final String name;
}

class _StubCallable extends HttpsCallablePlatform {
  _StubCallable(
    this._root,
    super.functions,
    super.origin,
    super.name,
    super.options,
    super.uri,
  );

  final StubFunctionsPlatform _root;

  @override
  Future<dynamic> call([dynamic parameters]) {
    _root.sent.add((
      name: name,
      uri: uri,
      region: functions.region,
      emulator: origin,
      data: parameters,
      timeout: options.timeout,
      limitedUseAppCheckToken: options.limitedUseAppCheckToken,
    ));
    return _root.onCall();
  }
}
