import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:wonzy_firebase/src/core/fire_clock.dart';
import 'package:wonzy_firebase/src/remote_config/remote_config_error.dart';
import 'package:wonzy_firebase/src/remote_config/remote_config_error_mapper.dart';
import 'package:wonzy_firebase/src/remote_config/remote_config_options.dart';
import 'package:wonzy_firebase/src/remote_config/remote_parameter.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// Remote Config with typed parameters and results.
///
/// ```dart
/// const maxMembers = RemoteInt('max_members', defaultValue: 30);
///
/// final config = WonzyRemoteConfig(FirebaseRemoteConfig.instance);
/// await config.refresh();
/// final limit = config.value(maxMembers);
/// ```
///
/// Everybody who has the app can read all values, so never put a secret there.
final class WonzyRemoteConfig {
  /// Wraps [nativeRemoteConfig]. Create one and share it.
  ///
  /// The [options] reach the SDK with the first [refresh]. Throws an
  /// [ArgumentError] when they cannot work.
  ///
  /// The [clock] says how old the last fetch is. Tests can give their own.
  WonzyRemoteConfig(
    this.nativeRemoteConfig, {
    RemoteConfigOptions options = const RemoteConfigOptions(),
    FireClock clock = systemClock,
  }) : _options = options,
       _clock = clock {
    checkRemoteConfigOptions(options);
  }

  /// The instance of the SDK, for what this package does not cover, such as
  /// custom signals.
  ///
  /// Its `setDefaults` has no effect on [value], which takes the default of the
  /// parameter.
  final FirebaseRemoteConfig nativeRemoteConfig;

  final RemoteConfigOptions _options;
  final FireClock _clock;

  /// The last text of each parameter, and what it was read as.
  final _read = Expando<(String, Object?)>();

  /// What was reported already, so that a build method reports it once.
  final _reported = <(String, Type, String?)>{};

  bool _isConfigured = false;
  Future<RemoteConfigResult<bool>>? _refreshing;

  /// The fetch that the SDK is busy with. It goes on after a timeout.
  Future<void>? _fetching;

  /// The value of [parameter] right now. Never waits and never throws.
  ///
  /// That is the last active value from the server, which the device keeps
  /// between two starts of the app and offline. On the web it is there only
  /// after a [refresh], a failed one too.
  ///
  /// It is [RemoteParameter.defaultValue] before the first [refresh], when the
  /// server has no value, and when its value has the wrong type. In the last
  /// case [RemoteConfigOptions.onUnexpectedError] gets a
  /// [RemoteConfigErrorCode.invalidValue], once for each value.
  ///
  /// Cheap enough for a build method: a value is read only once, so a model is
  /// the same object until the value changes.
  T value<T>(RemoteParameter<T> parameter) {
    String? text;
    try {
      final native = nativeRemoteConfig.getValue(parameter.name);
      if (native.source != ValueSource.valueRemote) {
        return parameter.defaultValue;
      }
      text = native.asString();
      if (_read[parameter] case (final last, final T value) when last == text) {
        return value;
      }
      final value = readParameter(parameter, text);
      _read[parameter] = (text, value);
      return value;
    } on Object catch (error, stackTrace) {
      if (text != null) _read[parameter] = (text, parameter.defaultValue);
      if (_reported.add((parameter.name, parameter.runtimeType, text))) {
        _report(
          text == null
              // A browser without IndexedDB has no Remote Config at all.
              ? toRemoteConfigError(error, stackTrace)
              : RemoteConfigError(
                  RemoteConfigErrorCode.invalidValue,
                  parameter: parameter.name,
                  message: error is FormatException ? error.message : '$error',
                  cause: error,
                  stackTrace: stackTrace,
                ),
        );
      }
      return parameter.defaultValue;
    }
  }

  /// Fetches the values from the server and makes them active. `true` means
  /// that [value] has something new.
  ///
  /// Does not ask the server while the last values are younger than
  /// [RemoteConfigOptions.minimumFetchInterval], and succeeds then. Costs
  /// nothing but the request.
  ///
  /// Never throws, and never waits longer than [RemoteConfigOptions.timeout].
  /// After a failure the values stay as they are, so an app can go on. Offline
  /// it fails with [RemoteConfigErrorCode.unavailable]. Nothing tries again:
  /// call it at the next start of the app. An answer that comes after a
  /// [RemoteConfigErrorCode.timeout] is active after the next refresh that
  /// succeeds.
  ///
  /// Calls at the same time share one request, and a call after a timeout waits
  /// for the request that is still running. On Apple platforms a call during
  /// the request of a live update fails with [RemoteConfigErrorCode.cancelled],
  /// and the SDK gives up that request too. So refresh first, and then listen
  /// to [watchUpdates].
  Future<RemoteConfigResult<bool>> refresh() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<RemoteConfigResult<bool>> _refresh() async {
    var isOver = false;

    Future<bool> fetchAndActivate() async {
      await (_fetching ??= _fetch().whenComplete(() => _fetching = null));
      // Nothing changes after the app has got its failure.
      if (isOver) return false;
      // Not fetchAndActivate of the SDK: on Apple platforms it says that there
      // is something new each time, and hides an error of this step.
      return nativeRemoteConfig.activate();
    }

    try {
      return FireSuccess(await fetchAndActivate().timeout(_options.timeout));
    } on Object catch (error, stackTrace) {
      isOver = true;
      return _failure(error, stackTrace);
    }
  }

  Future<void> _fetch() async {
    // Loads the stored values on the web.
    await nativeRemoteConfig.ensureInitialized();
    // Once, because on Apple platforms it cancels a running request, which can
    // be the one of a live update.
    if (!_isConfigured) {
      await nativeRemoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: sdkTimeoutOf(_options.timeout, isWeb: kIsWeb),
          minimumFetchInterval: _options.minimumFetchInterval,
        ),
      );
      _isConfigured = true;
    }
    final startedAt = _clock();
    await nativeRemoteConfig.fetch();
    // While another fetch runs, the SDK for Apple platforms says that this one
    // succeeded, without asking the server. The plugin does not pass on that
    // it is not true, but then the last fetch is older than it may be.
    if (_isApple &&
        startedAt.difference(nativeRemoteConfig.lastFetchTime) >
            _options.minimumFetchInterval) {
      throw FirebaseException(
        plugin: 'firebase_remote_config',
        code: 'cancelled',
        message: 'Another fetch was running, so the server was not asked.',
      );
    }
  }

  /// The names of the parameters that changed, each time somebody publishes in
  /// the console. [value] has the new values when the event arrives.
  ///
  /// Holds a connection while somebody listens and the app is in the
  /// foreground. Does not wait for [RemoteConfigOptions.minimumFetchInterval].
  /// Call [refresh] first: on the web no event comes before that, and on Apple
  /// platforms the two disturb each other.
  ///
  /// A failure is an event, and the stream goes on. It does not mean that the
  /// values are wrong, only that they can be old. But in general only the web
  /// has one. The plugin loses the errors of the SDK on phones and Macs, so
  /// there the stream is silent when live updates do not work.
  ///
  /// On Windows and Linux the only event is a failure with
  /// [RemoteConfigErrorCode.unsupportedPlatform].
  Stream<RemoteConfigResult<Set<String>>> watchUpdates() =>
      Stream.multi((controller) {
        final events = _hasLiveUpdates
            ? _updates().transform(
                StreamTransformer<
                  Set<String>,
                  RemoteConfigResult<Set<String>>
                >.fromHandlers(
                  handleData: (names, sink) => sink.add(FireSuccess(names)),
                  handleError: (error, stackTrace, sink) =>
                      sink.add(_failure(error, stackTrace)),
                ),
              )
            : Stream.value(
                const FireFailure<Set<String>, RemoteConfigError>(
                  RemoteConfigError(RemoteConfigErrorCode.unsupportedPlatform),
                ),
              );
        unawaited(controller.addStream(events).whenComplete(controller.close));
      });

  /// Not the stream of the SDK directly, because getting it can throw on the
  /// web.
  Stream<Set<String>> _updates() async* {
    yield* nativeRemoteConfig.onConfigUpdated.asyncMap((update) async {
      await nativeRemoteConfig.activate();
      return update.updatedKeys;
    });
  }

  RemoteConfigResult<T> _failure<T>(Object error, StackTrace stackTrace) {
    final mapped = toRemoteConfigError(error, stackTrace);
    _report(mapped);
    return FireFailure(mapped);
  }

  void _report(RemoteConfigError error) {
    final listener = _options.onUnexpectedError;
    if (listener != null && error.isUnexpected) {
      // A zone, because the listener may be async and fail later.
      runZonedGuarded(() => listener(error), (_, _) {});
    }
  }
}

bool get _isApple =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// The SDK for Windows has the call and never sends an event. The one for Linux
/// does not exist.
bool get _hasLiveUpdates =>
    kIsWeb ||
    switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.fuchsia => false,
    };
