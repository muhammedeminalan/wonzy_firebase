import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';

const _channel = MethodChannel('plugins.flutter.io/firebase_messaging');

Map<String, Object?> _message(String id) => {
  'messageId': id,
  'data': {'id': id},
};

/// What `FlutterFirebaseMessagingPlugin.java` does with opened messages, in
/// `handleNotificationIntent` and `getInitialMessage`.
class _AndroidPlugin {
  /// The messages on the disk of the device.
  final _stored = <String>{};

  /// The message in the intent of the activity.
  String? _intent;

  /// Both are gone when Android stops the process.
  final _consumed = <String>{};
  String? _initial;

  /// A tap on a notification, which starts the app or brings it back.
  void tap(String id, {bool isRunning = true}) {
    _stored.add(id);
    _intent = _initial = id;
    if (!isRunning) return;
    ui.channelBuffers.push(
      _channel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('Messaging#onMessageOpenedApp', _message(id)),
      ),
      (_) {},
    );
  }

  /// The user comes back from the list of recent apps after Android has stopped
  /// the process. The activity still has the intent that started it.
  void restart({required String intent}) {
    _consumed.clear();
    _initial = null;
    _intent = intent;
  }

  Map<String, Object?>? getInitialMessage() {
    if (_initial case final id?) {
      _initial = null;
      return _message(id);
    }
    final id = _intent;
    if (id == null || _consumed.contains(id) || !_stored.remove(id)) {
      return null;
    }
    _consumed.add(id);
    return _message(id);
  }
}

/// Runs the Dart code of the SDK, with a stand-in for the code of Android.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  void answer(Object? Function(MethodCall call) handler) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, (call) async => handler(call));

  setUpAll(Firebase.initializeApp);

  // In one test, as the SDK keeps its state as long as the app runs.
  test('Android has every opened message once, also after a restart', () async {
    final plugin = _AndroidPlugin()..tap('cold', isRunning: false);
    answer(
      (call) => call.method == 'Messaging#getInitialMessage'
          ? plugin.getInitialMessage()
          : null,
    );

    final messaging = WonzyMessaging(FirebaseMessaging.instance);
    await pumpEventQueue();
    plugin.tap('warm');
    await pumpEventQueue();

    final heard = <String>[];
    messaging
        .watchOpened((data) => data['id']!)
        .listen((event) => heard.add(event.dataOrNull!.payload));
    await pumpEventQueue();
    plugin.tap('later');
    await pumpEventQueue();
    expect(heard, ['cold', 'warm', 'later']);

    plugin.restart(intent: 'cold');
    expect(await FirebaseMessaging.instance.getInitialMessage(), isNull);
  });

  test('an error of Android keeps the meaning of its text', () async {
    const text = 'java.io.IOException: SERVICE_NOT_AVAILABLE';
    answer(
      (call) => call.method == 'Messaging#getToken'
          ? throw PlatformException(
              code: 'firebase_messaging',
              message: text,
              details: {'code': 'unknown', 'message': text},
            )
          : null,
    );

    final result = await WonzyMessaging(FirebaseMessaging.instance).getToken();

    expect(result.errorOrNull?.code, MessagingErrorCode.unavailable);
    expect(result.errorOrNull?.message, contains(text));
  });
}
