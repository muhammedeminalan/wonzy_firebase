import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_messaging/src/messaging_platform.dart';

/// The SDK. Whatever is not overridden throws.
///
/// The events of opened and received messages are static in the SDK: send them
/// with [openFromBackground] and [receiveInForeground].
class StubMessaging extends Fake implements FirebaseMessaging {
  /// One line for every call, in order.
  final calls = <String>[];

  /// Thrown by every call while it is set, except [getNotificationSettings].
  Object? error;

  /// Thrown by [getNotificationSettings] while it is set.
  Object? settingsError;

  /// How often [getInitialMessage] was called.
  int initialCalls = 0;

  /// Every call waits for this, and answers at once while it is `null`.
  Future<void>? delay;

  /// What [getInitialMessage] answers, once, as in the SDK.
  Future<RemoteMessage?> Function() initialMessage = () async => null;

  /// Whether the browser has push messages.
  bool isBrowserSupported = true;

  AuthorizationStatus status = AuthorizationStatus.authorized;

  /// What the user chooses in the dialog of the system.
  AuthorizationStatus? choice;

  String? token = 'token-1';

  final tokens = StreamController<String>.broadcast(sync: true);

  Future<T> _answer<T>(String call, T Function() value) async {
    calls.add(call);
    if (delay case final delay?) await delay;
    if (error case final error?) {
      Error.throwWithStackTrace(error, StackTrace.current);
    }
    return value();
  }

  @override
  Future<RemoteMessage?> getInitialMessage() {
    initialCalls++;
    final answer = initialMessage;
    initialMessage = () async => null;
    return answer();
  }

  @override
  Future<bool> isSupported() async => isBrowserSupported;

  @override
  Future<NotificationSettings> getNotificationSettings() async {
    calls.add('getNotificationSettings');
    if (settingsError case final error?) {
      Error.throwWithStackTrace(error, StackTrace.current);
    }
    return settingsOf(status);
  }

  @override
  Future<NotificationSettings> requestPermission({
    bool alert = true,
    bool announcement = false,
    bool badge = true,
    bool carPlay = false,
    bool criticalAlert = false,
    bool provisional = false,
    bool sound = true,
    bool providesAppNotificationSettings = false,
  }) => _answer('requestPermission $provisional', () {
    status = choice ?? status;
    return settingsOf(status);
  });

  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) => _answer('getToken $vapidKey', () => token);

  @override
  Stream<String> get onTokenRefresh => tokens.stream;

  @override
  Future<void> deleteToken() => _answer('deleteToken', () {});

  @override
  Future<void> subscribeToTopic(String topic) =>
      _answer('subscribe $topic', () {});

  @override
  Future<void> setAutoInitEnabled(bool enabled) =>
      _answer('auto init $enabled', () {});

  @override
  Future<void> setForegroundNotificationPresentationOptions({
    bool alert = false,
    bool badge = false,
    bool sound = false,
  }) => _answer('present', () {});

  @override
  Future<void> unsubscribeFromTopic(String topic) =>
      _answer('unsubscribe $topic', () {});
}

/// What the SDK says about notifications.
NotificationSettings settingsOf(AuthorizationStatus status) =>
    NotificationSettings(
      authorizationStatus: status,
      alert: AppleNotificationSetting.notSupported,
      announcement: AppleNotificationSetting.notSupported,
      badge: AppleNotificationSetting.notSupported,
      carPlay: AppleNotificationSetting.notSupported,
      criticalAlert: AppleNotificationSetting.notSupported,
      lockScreen: AppleNotificationSetting.notSupported,
      notificationCenter: AppleNotificationSetting.notSupported,
      providesAppNotificationSettings: AppleNotificationSetting.notSupported,
      showPreviews: AppleShowPreviewSetting.notSupported,
      sound: AppleNotificationSetting.notSupported,
      timeSensitive: AppleNotificationSetting.notSupported,
    );

/// A message with an id, and with the same id as data.
RemoteMessage message(String id) =>
    RemoteMessage(messageId: id, data: {'id': id});

/// A tap on a notification while the app is in the background.
void openFromBackground(RemoteMessage message) =>
    FirebaseMessagingPlatform.onMessageOpenedApp.add(message);

/// A message while the app is open.
void receiveInForeground(RemoteMessage message) =>
    FirebaseMessagingPlatform.onMessage.add(message);

/// Runs the rest of the test as if it were on [platform].
void runOn(TargetPlatform platform) {
  debugDefaultTargetPlatformOverride = platform;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
}

/// Runs the rest of the test as if it were in a browser.
void runOnWeb() {
  debugIsWebOverride = true;
  addTearDown(() => debugIsWebOverride = null);
}
