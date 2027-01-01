import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:meta/meta.dart';

/// A push message whose data was read by the app.
@immutable
final class FireMessage<T> {
  /// Creates a message, for example for a fake in a test.
  const FireMessage({required this.payload, required this.nativeMessage});

  /// What the decoder of the app made out of the data.
  final T payload;

  /// The message of the SDK, for what this class does not have.
  final RemoteMessage nativeMessage;

  /// The title of the notification. `null` for a message without one, and when
  /// the server sent the key of a translation instead.
  String? get title => nativeMessage.notification?.title;

  /// The text of the notification. `null` in the same cases as [title].
  String? get body => nativeMessage.notification?.body;

  /// The address of the image of the notification, whatever the platform.
  String? get imageUrl {
    final notification = nativeMessage.notification;
    return notification?.android?.imageUrl ??
        notification?.apple?.imageUrl ??
        notification?.web?.image;
  }

  /// Without the payload: it can hold something personal.
  @override
  String toString() => 'FireMessage<$T>(${nativeMessage.messageId})';
}

/// The data of [message], with text only.
///
/// FCM sends nothing else. A payload written for Apple can have other values
/// next to `aps`.
Map<String, String> messageData(RemoteMessage message) => {
  for (final MapEntry(:key, :Object? value) in message.data.entries)
    if (value != null) key: value is String ? value : jsonEncode(value),
};
