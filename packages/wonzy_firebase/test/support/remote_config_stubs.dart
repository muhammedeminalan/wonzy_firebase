import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:firebase_remote_config_platform_interface/firebase_remote_config_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// A value as the plugin makes it. Its own constructor is protected.
class StubRemoteConfigValue extends RemoteConfigValue {
  StubRemoteConfigValue(String? text, ValueSource source)
    : super(text == null ? null : utf8.encode(text), source);
}

/// Answers in the place of the native SDKs, below the Dart part of the plugin.
///
/// Keeps the three states of a value apart as they do: on the server, fetched,
/// and active.
class StubRemoteConfigPlatform extends FirebaseRemoteConfigPlatform {
  StubRemoteConfigPlatform()
    : super(appInstance: RemoteConfigStubApp('app${_count++}'));

  static int _count = 0;

  /// The values in the console.
  Map<String, String> server = {};

  /// What the app made with `setDefaults`, and not the server.
  Map<String, String> nativeDefaults = {};

  Map<String, String> _fetched = {};
  Map<String, String> _active = {};

  /// The calls that reached the native side, in order.
  final calls = <String>[];

  /// The settings of the last call.
  RemoteConfigSettings? sentSettings;

  /// The time of the device, which the SDK stores with each fetch.
  DateTime now = DateTime.utc(2027);

  /// Whether the SDK for Apple platforms is busy with a fetch of its own. Then
  /// it says that another one succeeded, and does nothing.
  bool isBusy = false;

  /// Runs before each call, for example to throw or to wait.
  FutureOr<void> Function(String call) onCall = (_) {};

  /// Runs before a value or the stream is read, for example to throw.
  void Function() onRead = () {};

  /// The live updates, as names of parameters.
  final updates = StreamController<RemoteConfigUpdate>.broadcast();

  /// Makes this the native side and returns an SDK that talks to it.
  FirebaseRemoteConfig sdk() {
    FirebaseRemoteConfigPlatform.instance = this;
    // The SDK keeps one instance per app, so each test needs its own.
    return FirebaseRemoteConfig.instanceFor(app: app);
  }

  /// Publishes [values], as the console does: the SDK fetches them by itself.
  void publish(Map<String, String> values) {
    server = {...server, ...values};
    _fetched = server;
    updates.add(RemoteConfigUpdate(values.keys.toSet()));
  }

  Future<void> _call(String name) async {
    calls.add(name);
    await onCall(name);
  }

  @override
  FirebaseRemoteConfigPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseRemoteConfigPlatform setInitialValues({
    required Map<dynamic, dynamic> remoteConfigValues,
  }) => this;

  @override
  Future<void> ensureInitialized() => _call('ensureInitialized');

  @override
  Future<void> setConfigSettings(RemoteConfigSettings settings) async {
    await _call('setConfigSettings');
    sentSettings = settings;
  }

  @override
  Future<void> fetch() async {
    await _call('fetch');
    if (isBusy) return;
    _fetched = server;
    lastFetchTime = now;
  }

  @override
  DateTime lastFetchTime = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  Future<bool> activate() async {
    await _call('activate');
    final isNew = !mapEquals(_fetched, _active);
    _active = _fetched;
    return isNew;
  }

  @override
  RemoteConfigValue getValue(String key) {
    onRead();
    if (_active[key] case final text?) {
      return StubRemoteConfigValue(text, ValueSource.valueRemote);
    }
    if (nativeDefaults[key] case final text?) {
      return StubRemoteConfigValue(text, ValueSource.valueDefault);
    }
    return StubRemoteConfigValue(null, ValueSource.valueStatic);
  }

  @override
  Stream<RemoteConfigUpdate> get onConfigUpdated {
    onRead();
    return updates.stream;
  }
}

/// An app that was never started. The SDK only asks for its name.
class RemoteConfigStubApp extends Fake implements FirebaseApp {
  RemoteConfigStubApp(this.name);

  @override
  final String name;
}
