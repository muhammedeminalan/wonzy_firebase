// Firebase replaces tokens with installation ids, which firebase_messaging 16
// does not have yet, so there tokens are not deprecated.
// ignore_for_file: deprecated_member_use, unnecessary_ignore

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';
import 'package:wonzy_firebase_messaging/src/fire_message.dart';
import 'package:wonzy_firebase_messaging/src/messaging_config.dart';
import 'package:wonzy_firebase_messaging/src/messaging_error.dart';
import 'package:wonzy_firebase_messaging/src/messaging_guard.dart';
import 'package:wonzy_firebase_messaging/src/messaging_permission.dart';
import 'package:wonzy_firebase_messaging/src/messaging_platform.dart';
import 'package:wonzy_firebase_messaging/src/opened_messages.dart';

/// Firebase Cloud Messaging with typed results.
///
/// ```dart
/// final messaging = WonzyMessaging(FirebaseMessaging.instance);
/// ```
///
/// Create it in `main()`, before `runApp()`: from then on it keeps the messages
/// that open the app, until something listens to [watchOpened].
///
/// No method throws for something that can happen in normal use: it returns a
/// [FireFailure] with a [MessagingErrorCode].
///
/// The handler for messages in the background is not part of this class. The
/// system starts it without the rest of the app, so it has to be a top-level
/// function that is given to `FirebaseMessaging.onBackgroundMessage`.
final class WonzyMessaging {
  /// Wraps [nativeMessaging]. Create one and share it.
  ///
  /// Asks the SDK which message has started the app. Do not call
  /// `nativeMessaging.getInitialMessage()` yourself: on iOS only the first call
  /// has the message, and on Android it would come twice.
  ///
  /// Throws an [ArgumentError] when [config] cannot work.
  WonzyMessaging(
    this.nativeMessaging, {
    MessagingConfig config = const MessagingConfig(),
  }) : _config = config,
       _guard = MessagingGuard(config) {
    checkMessagingConfig(config);
    _opened = OpenedMessages.of(nativeMessaging);
  }

  /// The instance of the SDK, for what this package does not cover.
  ///
  /// Its calls throw a [FirebaseException] instead of returning a failure.
  final FirebaseMessaging nativeMessaging;

  final MessagingConfig _config;
  final MessagingGuard _guard;
  late final OpenedMessages _opened;

  /// Whether the app may show notifications. Does not ask the user.
  ///
  /// Works offline. Fails with [MessagingErrorCode.unsupportedPlatform] where
  /// there are no push messages.
  @useResult
  Future<MessagingResult<MessagingPermission>> getPermission() => _guard.run(
    () => _whereSupported(
      () async =>
          _permissionOf(await nativeMessaging.getNotificationSettings()),
    ),
  );

  /// The requests that wait for an answer of the user, for all objects with the
  /// same SDK instance: Android fails when it is asked with the dialog open.
  static final _requests =
      Expando<Map<bool, Future<MessagingResult<MessagingPermission>>>>();

  /// Asks the user to allow notifications, and returns what they chose.
  ///
  /// The system shows its dialog once, and on Android 13 and newer once more
  /// after a refusal. After that, and on Android 12 and older, this returns the
  /// state at once: [MessagingPermission] has a table. So explain first what
  /// the notifications are for, and ask after that.
  ///
  /// With [provisional], iOS and macOS do not ask: notifications arrive
  /// quietly, and the user decides on the first one. Other platforms ignore it.
  ///
  /// Call it from the handler of a tap on the web: browsers ignore it
  /// otherwise. There is no time limit, because it waits for the user. A second
  /// call while the dialog is open gets the same answer. Works offline.
  ///
  /// iOS can say [MessagingPermission.notAsked] right after the answer, when a
  /// dialog of an earlier installation of the app was still open.
  /// [getPermission] is right a moment later.
  @useResult
  Future<MessagingResult<MessagingPermission>> requestPermission({
    bool provisional = false,
  }) {
    final running = _requests[nativeMessaging] ??= {};
    // Android has only one kind of request.
    final kind = provisional && !isAndroid;
    return running[kind] ??= _guard
        .runWithUser(
          () => _whereSupported(
            () => _askForPermission(isProvisional: provisional),
          ),
        )
        .whenComplete(() {
          // whenComplete would wait for it, and it is the same future.
          unawaited(running.remove(kind));
        });
  }

  Future<MessagingPermission> _askForPermission({
    required bool isProvisional,
  }) async {
    try {
      return _permissionOf(
        await nativeMessaging.requestPermission(provisional: isProvisional),
      );
    } on FirebaseException {
      // macOS answers with an error after the user has refused.
      final state = _permissionOf(
        await nativeMessaging.getNotificationSettings(),
      );
      if (state == MessagingPermission.blocked) return state;
      rethrow;
    }
  }

  MessagingPermission _permissionOf(NotificationSettings settings) =>
      messagingPermissionOf(settings.authorizationStatus);

  /// The address of this app on this device, for your server.
  ///
  /// Use [watchToken] to keep the server up to date. This is for the moment
  /// after the user has allowed notifications on the web, where tokens have no
  /// stream.
  ///
  /// Needs the network for the first token, and returns the same one offline
  /// later. Needs no permission, except on the web, where this does not ask for
  /// it. Fails with
  ///
  /// - [MessagingErrorCode.apnsTokenMissing] on Apple platforms, often in the
  ///   first seconds after the start,
  /// - [MessagingErrorCode.permissionDenied] on the web: call
  ///   [requestPermission] first,
  /// - [MessagingErrorCode.misconfigured] on the web without
  ///   [MessagingConfig.webVapidKey], and where the app has replaced tokens
  ///   with installation ids,
  /// - [MessagingErrorCode.unsupportedPlatform],
  ///   [MessagingErrorCode.unavailable] or [MessagingErrorCode.timeout].
  @useResult
  Future<MessagingResult<String>> getToken() async {
    if (isWeb) {
      if (_config.webVapidKey?.isEmpty ?? true) {
        return _guard.failure(_noVapidKey, StackTrace.current);
      }
      // The SDK would ask the user here, and a browser refuses that outside of
      // the handler of a tap.
      switch (await getPermission()) {
        case FireSuccess(data: MessagingPermission.granted):
          break;
        case FireSuccess():
          return const FireFailure(_noPermission);
        case FireFailure(:final error):
          return FireFailure(error);
      }
    }
    return _guard.run(
      () => _whereSupported(() async {
        final token = await nativeMessaging.getToken(
          vapidKey: _config.webVapidKey,
        );
        if (token == null || token.isEmpty) {
          throw StateError('The SDK returned no token.');
        }
        return token;
      }),
    );
  }

  /// The token now, and every new one. Send each of them to your server.
  ///
  /// The first event can be a failure, for the reasons of [getToken]. The
  /// stream goes on, and has the token as soon as there is one: on Apple
  /// platforms, [MessagingErrorCode.apnsTokenMissing] and a second later the
  /// token is a normal start. The same token does not come twice in a row.
  ///
  /// The web has no events for new tokens: there, this is only the token of
  /// now. Listen at every start of the app, and call [getToken] after the user
  /// has allowed notifications.
  ///
  /// Each listener has its own subscription, and gets the current token first.
  @useResult
  Stream<MessagingResult<String>> watchToken() => Stream.multi((controller) {
    String? last;
    void add(String token) {
      if (token == last) return;
      last = token;
      controller.add(FireSuccess(token));
    }

    final changes = nativeMessaging.onTokenRefresh.listen(
      add,
      onError: (Object error, StackTrace stackTrace) =>
          controller.add(_guard.failure(error, stackTrace)),
    );
    controller.onCancel = changes.cancel;
    unawaited(
      getToken().then((result) {
        // A token that came during the call is newer than its answer.
        if (last != null) return;
        last = result.dataOrNull;
        controller.add(result);
      }),
    );
  });

  /// Makes the token of this device useless, for example when somebody signs
  /// out. Topics belong to the token, so subscribe again after a new one.
  ///
  /// Your server hears about it only when it sends the next message. So remove
  /// the token there too, and do it first.
  ///
  /// [getToken] creates a new token afterwards, and so does the next start of
  /// the app, unless automatic initialization is off.
  ///
  /// Needs the network. Fails with [MessagingErrorCode.apnsTokenMissing],
  /// [MessagingErrorCode.unavailable], [MessagingErrorCode.timeout] or
  /// [MessagingErrorCode.unsupportedPlatform]. The old token can still work
  /// then.
  @useResult
  Future<MessagingResult<void>> deleteToken() =>
      _guard.run(() => _whereSupported(nativeMessaging.deleteToken));

  /// Subscribes this device to [topic]. A topic exists as soon as somebody
  /// subscribes to it.
  ///
  /// Everybody can subscribe to every topic, so a topic is not for private
  /// messages. A device can have 2000 of them, and the SDK cannot list them.
  ///
  /// Needs the network. The native SDK remembers a call that did not get
  /// through and tries again, so after [MessagingErrorCode.timeout] or
  /// [MessagingErrorCode.unavailable] the device can still be subscribed later.
  /// That does not help after [MessagingErrorCode.apnsTokenMissing]: wait for
  /// [watchToken] before you subscribe.
  ///
  /// Fails with [MessagingErrorCode.invalidTopic] for a name that is not
  /// allowed, and with [MessagingErrorCode.unsupportedPlatform] on the web,
  /// where only your server can subscribe a token.
  @useResult
  Future<MessagingResult<void>> subscribeToTopic(String topic) =>
      _onTopic(topic, nativeMessaging.subscribeToTopic);

  /// Ends the subscription of this device to [topic]. Works for a topic that
  /// the device does not have.
  ///
  /// Fails for the same reasons as [subscribeToTopic].
  @useResult
  Future<MessagingResult<void>> unsubscribeFromTopic(String topic) =>
      _onTopic(topic, nativeMessaging.unsubscribeFromTopic);

  Future<MessagingResult<void>> _onTopic(
    String topic,
    Future<void> Function(String topic) action,
  ) async {
    if (isWeb) return const FireFailure(_noTopics);
    // The SDK only has an assertion for this.
    if (!_topicName.hasMatch(topic)) {
      return _guard.failure(_invalidTopic, StackTrace.current);
    }
    return _guard.run(() => _whereSupported(() => action(topic)));
  }

  /// The messages that somebody opened, by a tap on the notification: the one
  /// that has started the app, and every later one.
  ///
  /// ```dart
  /// messaging.watchOpened(Push.fromJson).listen((event) {
  ///   switch (event) {
  ///     case FireSuccess(data: FireMessage(:final payload)):
  ///       openChat(payload.chatId);
  ///     case FireFailure():
  ///       openHome();
  ///   }
  /// });
  /// ```
  ///
  /// Each message comes once while the app runs. It waits until somebody
  /// listens, so listen in the place where the app is ready to go somewhere,
  /// for example behind the sign-in screen. There is one listener at a time in
  /// the whole app: a new one takes the place of the old one, whose stream
  /// ends. Messages with the same id count as one.
  ///
  /// On Android the message that started the app can come again after the
  /// system has stopped the process. This package asks the SDK to forget it,
  /// but the process can end before that. If a second time would hurt, store
  /// the last [RemoteMessage.messageId] and compare.
  ///
  /// [decode] gets the `data` of the message. Values that are not text, which
  /// only a payload for Apple platforms can have, are written as JSON. Whatever
  /// it throws becomes a failure with [MessagingErrorCode.parse], and
  /// the stream goes on.
  ///
  /// Nothing comes on the web: the browser opens the `link` of the message, or
  /// your service worker decides. Nothing comes for a notification that another
  /// plugin has shown either: that plugin has its own event.
  @useResult
  Stream<MessagingResult<FireMessage<T>>> watchOpened<T>(
    T Function(Map<String, String> data) decode,
  ) => _decoded(_opened.stream, decode);

  /// The messages that arrive while the app is open and visible.
  ///
  /// The system shows no notification for them, so show something yourself.
  /// On Apple platforms it can show one: call
  /// `nativeMessaging.setForegroundNotificationPresentationOptions`.
  ///
  /// Every listener gets the messages that come while it listens. While nobody
  /// does, they are lost, except on Android with `firebase_messaging` 17.1 or
  /// newer: the next listener gets those of the last 60 seconds, 50 at most. On
  /// the web, messages come after a successful [getToken] in the same session.
  ///
  /// [decode] works as in [watchOpened].
  @useResult
  Stream<MessagingResult<FireMessage<T>>> watchForeground<T>(
    T Function(Map<String, String> data) decode,
  ) => _decoded(FirebaseMessaging.onMessage, decode);

  Stream<MessagingResult<FireMessage<T>>> _decoded<T>(
    Stream<RemoteMessage> messages,
    T Function(Map<String, String> data) decode,
  ) => messages.transform(
    StreamTransformer.fromHandlers(
      handleData: (message, sink) => sink.add(_decode(message, decode)),
      handleError: (error, stackTrace, sink) =>
          sink.add(_guard.failure(error, stackTrace)),
    ),
  );

  MessagingResult<FireMessage<T>> _decode<T>(
    RemoteMessage message,
    T Function(Map<String, String> data) decode,
  ) {
    try {
      return FireSuccess(
        FireMessage(
          payload: decode(messageData(message)),
          nativeMessage: message,
        ),
      );
    } on Object catch (error, stackTrace) {
      return _guard.failure(
        MessagingError(
          MessagingErrorCode.parse,
          message: 'The data of message ${message.messageId} does not fit.',
          cause: error,
          stackTrace: stackTrace,
        ),
        stackTrace,
      );
    }
  }

  /// Runs [action], and throws an [UnsupportedError] where there are no push
  /// messages.
  Future<T> _whereSupported<T>(Future<T> Function() action) async {
    if (!isWeb && !isMobileOrMac) {
      throw UnsupportedError('This platform has no push messages.');
    }
    try {
      return await action();
    } on Object {
      // Not before the call: a browser shows its dialog only right after a tap.
      if (isWeb && !await nativeMessaging.isSupported()) {
        throw UnsupportedError('This browser has no push messages.');
      }
      rethrow;
    }
  }
}

/// The rule of `FirebaseMessaging.subscribeToTopic` in the SDK.
final _topicName = RegExp(r'^[a-zA-Z0-9\-_.~%]{1,900}$');

const _noVapidKey = MessagingError(
  MessagingErrorCode.misconfigured,
  message: 'The web needs MessagingConfig.webVapidKey.',
);

const _noPermission = MessagingError(
  MessagingErrorCode.permissionDenied,
  message: 'A token on the web needs the permission. Ask for it first.',
);

const _noTopics = MessagingError(
  MessagingErrorCode.unsupportedPlatform,
  message: 'There are no topics on the web. Your server can add a token.',
);

const _invalidTopic = MessagingError(
  MessagingErrorCode.invalidTopic,
  message: 'A topic has 1 to 900 letters, digits or the characters -_.~%',
);
