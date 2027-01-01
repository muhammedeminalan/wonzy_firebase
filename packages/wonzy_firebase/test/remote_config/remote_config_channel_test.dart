import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/remote_config.dart';

import '../support/remote_config_stubs.dart';

const _api =
    'dev.flutter.pigeon.firebase_remote_config_platform_interface'
    '.FirebaseRemoteConfigHostApi.';
const _updates = EventChannel(
  'plugins.flutter.io/firebase_remote_config_updated',
);

/// Runs the whole Dart part of the plugin, and answers as the native code does.
void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  var apps = 0;

  /// The format of the generated code of the plugin: a list with the answer, or
  /// with the code, the message and the details of an error.
  void answer(String method, List<Object?> reply) {
    messenger.setMockMessageHandler(
      '$_api$method',
      (_) async => const StandardMessageCodec().encodeMessage(reply),
    );
    addTearDown(() => messenger.setMockMessageHandler('$_api$method', null));
  }

  WonzyRemoteConfig create() => WonzyRemoteConfig(
    FirebaseRemoteConfig.instanceFor(
      app: RemoteConfigStubApp('channel${apps++}'),
    ),
  );

  setUp(() {
    answer('ensureInitialized', [null]);
    answer('setConfigSettings', [null]);
    answer('getProperties', [
      <String, Object>{
        'fetchTimeout': 15,
        'minimumFetchInterval': 43200,
        'lastFetchTime': 0,
        'lastFetchStatus': 'success',
      },
    ]);
    answer('fetch', [null]);
    answer('activate', [true]);
    answer('getAll', [
      <String, Object>{
        'max_members': {
          'value': Uint8List.fromList('50'.codeUnits),
          'source': 'remote',
        },
      },
    ]);
  });

  test('a value arrives', () async {
    final config = create();

    expect((await config.refresh()).dataOrNull, isTrue);
    expect(config.value(const RemoteInt('max_members', defaultValue: 30)), 50);
  });

  test('offline on Android is unavailable', () async {
    // FirebaseRemoteConfigPlugin.kt, for a FirebaseRemoteConfigClientException.
    const message = 'The client had an error while calling the backend!';
    answer('fetch', [
      'firebase_remote_config',
      message,
      {'code': 'internal', 'message': message},
    ]);

    final error = (await create().refresh()).errorOrNull!;

    expect(error.code, RemoteConfigErrorCode.unavailable);
    expect(error.message, message);
  });

  test(
    'a fetch that the SDK for Apple platforms skipped is a failure',
    () async {
      // RCNConfigFetch.m says success while another fetch runs. The time of the
      // last fetch in setUp is 0.
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final error = (await create().refresh()).errorOrNull!;

      expect(error.code, RemoteConfigErrorCode.cancelled);
    },
  );

  test('a fetch that fails on Windows is unavailable', () async {
    // firebase_remote_config_plugin.cpp, ParseError, for every reason.
    answer('fetch', ['throttle', 'An unknown error occurred', null]);

    final error = (await create().refresh()).errorOrNull!;

    expect(error.code, RemoteConfigErrorCode.unavailable);
  });

  test('a platform without the plugin is a failure with unknown', () async {
    messenger.setMockMessageHandler('${_api}ensureInitialized', null);
    final config = create();

    final error = (await config.refresh()).errorOrNull!;

    expect(error.code, RemoteConfigErrorCode.unknown);
    expect(config.value(const RemoteInt('max_members', defaultValue: 30)), 30);
  });

  test('live updates bring names and errors', () async {
    messenger.setMockStreamHandler(
      _updates,
      MockStreamHandler.inline(
        onListen: (_, events) => events
          ..error(code: 'firebase_remote_config', message: 'odd')
          ..success(['max_members']),
      ),
    );
    addTearDown(() => messenger.setMockStreamHandler(_updates, null));
    final config = create();

    final events = await config.watchUpdates().take(2).toList();

    expect(
      events.first.errorOrNull?.code,
      RemoteConfigErrorCode.updatesUnavailable,
    );
    expect(events.last.dataOrNull, {'max_members'});
    expect(config.value(const RemoteInt('max_members', defaultValue: 30)), 50);
  });
}
