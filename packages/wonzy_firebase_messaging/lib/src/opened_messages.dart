import 'dart:async';
import 'dart:collection';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:wonzy_firebase_messaging/src/messaging_platform.dart';

/// The messages that opened the app, each of them once while the app runs.
///
/// The SDK has two sources. `getInitialMessage()` has the message that started
/// the app, and `onMessageOpenedApp` drops what nobody listens to. A message
/// can also be in both: on Android, `getInitialMessage()` returns the last
/// message that was opened, also when the app was running already.
///
/// So this class asks early, and keeps what it hears until somebody listens.
final class OpenedMessages {
  /// The messages of [messaging]. There is one object for each instance of the
  /// SDK: two of them would take the messages away from each other.
  factory OpenedMessages.of(FirebaseMessaging messaging) =>
      _all[messaging] ??= OpenedMessages._(messaging);

  OpenedMessages._(FirebaseMessaging messaging) {
    // Listens as long as the app runs. First, because the native code can have
    // an event ready, which comes with the first call of the SDK.
    FirebaseMessaging.onMessageOpenedApp.listen(_open, onError: _fail);
    if (isMobileOrMac) unawaited(_askForInitialMessage(messaging));
  }

  static final _all = Expando<OpenedMessages>();

  /// The events that nobody has heard yet.
  final _waiting = Queue<void Function(MultiStreamController<RemoteMessage>)>();

  /// The ids of all messages so far. Few, because a person opens them.
  final _ids = <String>{};

  MultiStreamController<RemoteMessage>? _listener;

  /// What was opened, and what the SDK could not tell, as error events.
  ///
  /// There is one listener at a time. A new one takes the place of the old one,
  /// whose stream ends. While nobody listens, or the listener is paused, the
  /// events wait.
  late final Stream<RemoteMessage> stream = Stream.multi((controller) {
    final previous = _listener;
    _listener = controller;
    unawaited(previous?.close());
    controller
      ..onResume = _deliverSoon
      ..onCancel = () {
        if (identical(_listener, controller)) _listener = null;
      };
    _deliverSoon();
  });

  Future<void> _askForInitialMessage(FirebaseMessaging messaging) async {
    try {
      final message = await messaging.getInitialMessage();
      if (message == null) return;
      _open(message);
      // Android keeps the message on the device until it is asked again. The
      // next process would get it too, when the user comes back from the list
      // of recent apps.
      if (isAndroid) messaging.getInitialMessage().ignore();
    } on Object catch (error, stackTrace) {
      _fail(error, stackTrace);
    }
  }

  void _open(RemoteMessage message) {
    final id = message.messageId;
    if (id != null && !_ids.add(id)) return;
    _waiting.add((listener) => listener.addSync(message));
    _deliver();
  }

  void _fail(Object error, StackTrace stackTrace) {
    _waiting.add((listener) => listener.addErrorSync(error, stackTrace));
    _deliver();
  }

  /// Not at once: a listener that is just starting cannot take an event.
  void _deliverSoon() => scheduleMicrotask(_deliver);

  /// Hands over the events one by one. The listener can cancel or pause after
  /// each of them, as `stream.first` does, and the others have to stay here.
  void _deliver() {
    while (_waiting.isNotEmpty) {
      final listener = _listener;
      if (listener == null || listener.isPaused) return;
      _waiting.removeFirst()(listener);
    }
  }
}
