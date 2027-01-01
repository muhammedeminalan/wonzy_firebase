// The code of README.md and the guides, compiled and run. The last test fails
// when one of them has a block that is not in this file or in the example.
//
// The code prints, as examples do.
// ignore_for_file: avoid_print

import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';

import '../example/main.dart' as example;
import '../example/main.dart' show DefaultFirebaseOptions, Push;
import 'support/messaging_stubs.dart';
import 'support/snippets.dart';

@pragma('vm:entry-point')
Future<void> onBackgroundMessage(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  print('Got ${message.messageId} in the background.');
}

void main() {
  late StubMessaging sdk;
  late WonzyMessaging messaging;

  setUp(() {
    sdk = StubMessaging();
    messaging = WonzyMessaging(sdk);
  });

  test('opened messages', () async {
    final chats = <String>[];
    final openChat = chats.add;

    await expectLater(() async {
      messaging.watchOpened(Push.fromJson).listen((event) {
        switch (event) {
          case FireSuccess(:final data):
            openChat(data.payload.chatId);
          case FireFailure(:final error):
            print('This message cannot be read: ${error.message}');
        }
      });
      openFromBackground(const RemoteMessage(data: {'chatId': 'c1'}));
      openFromBackground(const RemoteMessage(messageId: 'id-2'));
      await pumpEventQueue();
    }, prints(startsWith('This message cannot be read: ')));

    expect(chats, ['c1']);
  });

  test('an app that remembers the last opened message', () async {
    final chats = <String>[];
    final openChat = chats.add;
    String? stored = 'id-1';
    Future<String?> loadLastOpenedId() async => stored;
    Future<void> saveLastOpenedId(String id) async => stored = id;

    Future<void> openOnce(FireMessage<Push> message) async {
      final id = message.nativeMessage.messageId;
      if (id != null && id == await loadLastOpenedId()) return;
      if (id != null) await saveLastOpenedId(id);
      openChat(message.payload.chatId);
    }

    for (final (id, chat) in [('id-1', 'a'), ('id-2', 'b'), (null, 'c')]) {
      await openOnce(
        FireMessage(
          payload: Push.fromJson({'chatId': chat}),
          nativeMessage: RemoteMessage(messageId: id),
        ),
      );
    }

    expect(chats, ['b', 'c']);
    expect(stored, 'id-2');
  });

  test('the permission', () async {
    Future<void> ask() async {
      final result = await messaging.requestPermission();

      switch (result.dataOrNull) {
        case MessagingPermission.granted || MessagingPermission.provisional:
          print('Notifications are on.');
        case MessagingPermission.blocked:
          // On Android also after a swipe: asking again shows the dialog.
          print(
            'Turn notifications on here, or in the settings of your device.',
          );
        case MessagingPermission.denied || MessagingPermission.notAsked || null:
          print('You can turn them on later.');
      }
    }

    const texts = {
      AuthorizationStatus.authorized: 'Notifications are on.\n',
      AuthorizationStatus.deniedPermanently:
          'Turn notifications on here, or in the settings of your device.\n',
      AuthorizationStatus.notDetermined: 'You can turn them on later.\n',
    };
    for (final MapEntry(key: status, value: text) in texts.entries) {
      sdk.status = status;
      await expectLater(ask, prints(text));
    }
  });

  test('the token', () async {
    final sent = <String>[];
    final sendToServer = sent.add;
    sdk.error = FirebaseException(plugin: 'x', code: 'apns-token-not-set');

    messaging.watchToken().listen((event) {
      switch (event) {
        case FireSuccess(data: final token):
          sendToServer(token);
        case FireFailure(
          error: MessagingError(code: MessagingErrorCode.apnsTokenMissing),
        ):
          // Normal on iOS right after the start. The token comes later.
          break;
        case FireFailure(:final error):
          print('No token: $error');
      }
    });
    await pumpEventQueue();
    sdk.tokens.add('token-1');
    await pumpEventQueue();

    expect(sent, ['token-1']);
  });

  test('messages in the foreground', () async {
    await expectLater(() async {
      messaging.watchForeground(Push.fromJson).listen((event) {
        if (event case FireSuccess(:final data)) {
          print('${data.title}: ${data.body}');
        }
      });
      receiveInForeground(
        const RemoteMessage(
          data: {'chatId': 'c1'},
          notification: RemoteNotification(title: 'Ada', body: 'Hello'),
        ),
      );
      await pumpEventQueue();
    }, prints('Ada: Hello\n'));
  });

  test('a topic that does not work', () async {
    Future<void> subscribe() async {
      final result = await messaging.subscribeToTopic('news');
      if (result case FireFailure(:final error)) {
        print('Not subscribed: $error');
      }
    }

    sdk.error = UnsupportedError('no');
    await expectLater(
      subscribe,
      prints(
        'Not subscribed: MessagingError(unsupportedPlatform, message: no)\n',
      ),
    );
  });

  test('the permission in one line', () async {
    Future<void> tell() async {
      final permission = (await messaging.getPermission()).dataOrNull;
      if (permission?.isAllowed ?? false) print('Notifications are on.');
    }

    sdk.status = AuthorizationStatus.provisional;
    await expectLater(tell, prints('Notifications are on.\n'));
    sdk.status = AuthorizationStatus.notDetermined;
    await expectLater(tell, prints(''));
  });

  test('the end of a token and of a topic', () async {
    Future<void> end() async {
      final deleted = await messaging.deleteToken();
      if (!deleted.isSuccess) print('The old token may still work.');

      final ended = await messaging.unsubscribeFromTopic('news');
      if (ended.isSuccess) print('No more news.');
    }

    await expectLater(end, prints('No more news.\n'));
    sdk.error = FirebaseException(plugin: 'x', code: 'apns-token-not-set');
    await expectLater(end, prints('The old token may still work.\n'));
  });

  test('the settings need an app', () {
    void report(MessagingError error, StackTrace? stackTrace) {}
    expect(() {
      final withSettings = WonzyMessaging(
        FirebaseMessaging.instance,
        config: MessagingConfig(
          timeout: const Duration(seconds: 30),
          onUnexpectedError: (error) => report(error, error.stackTrace),
        ),
      );
      return withSettings;
    }, throwsA(isA<FirebaseException>()));
  });

  test('every code and every state is in a table', () {
    final readme = File('README.md').readAsStringSync();
    for (final value in [
      ...MessagingErrorCode.values,
      ...MessagingPermission.values,
    ]) {
      expect(readme, contains('| `${value.name}` |'));
    }
  });

  test('the handler for the background', () {
    runOn(TargetPlatform.iOS);

    FirebaseMessaging.onBackgroundMessage(onBackgroundMessage);

    expect(FirebaseMessagingPlatform.onBackgroundMessage, onBackgroundMessage);
  });

  test('the calls of the SDK', () async {
    await messaging.nativeMessaging
        .setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
    await messaging.nativeMessaging.setAutoInitEnabled(true);

    expect(sdk.calls, ['present', 'auto init true']);
  });

  testWidgets('the example shows the chat of an opened message', (
    tester,
  ) async {
    example.messaging = WonzyMessaging(sdk);

    await tester.pumpWidget(const example.App());
    await tester.tap(find.text('Tap to get notifications.'));
    await tester.pump();
    expect(find.text('Notifications are on.'), findsOneWidget);

    openFromBackground(const RemoteMessage(data: {'chatId': 'c1'}));
    await tester.pumpAndSettle();
    expect(find.text('Chat c1'), findsOneWidget);
  });

  test('has every block of the README and of the guides', () {
    const sources = ['test/readme_test.dart', 'example/main.dart'];
    for (final document in ['README.md', 'doc/background-handler.md']) {
      expectSnippets(document, sources: sources);
    }
  });
}
