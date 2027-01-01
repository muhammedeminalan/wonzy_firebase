import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';

import 'support/messaging_stubs.dart';

class _Push {
  const _Push(this.chat);

  /// As `json_serializable` writes it.
  _Push.fromJson(Map<String, dynamic> json) : chat = json['chat'] as String;

  final String chat;
}

void main() {
  late WonzyMessaging messaging;
  late List<MessagingError> reported;

  setUp(() {
    reported = [];
    messaging = WonzyMessaging(
      StubMessaging(),
      config: MessagingConfig(onUnexpectedError: reported.add),
    );
  });

  group('watchForeground', () {
    test('has the messages that come while somebody listens', () async {
      final heard = <String>[];
      receiveInForeground(message('before'));
      final subscription = messaging
          .watchForeground((data) => data['id']!)
          .listen((event) => heard.add(event.dataOrNull!.payload));
      receiveInForeground(message('a'));
      receiveInForeground(message('b'));
      await pumpEventQueue();
      await subscription.cancel();

      expect(heard, ['a', 'b']);
    });

    test('every listener gets them', () async {
      final events = [
        messaging.watchForeground((data) => data['id']).first,
        messaging.watchForeground((data) => data['id']).first,
      ];
      receiveInForeground(message('a'));

      for (final event in await Future.wait(events)) {
        expect(event.dataOrNull?.payload, 'a');
      }
    });

    test('an error of the SDK is an event', () async {
      final event = messaging.watchForeground((data) => data).first;
      FirebaseMessagingPlatform.onMessage.addError(StateError('odd'));

      expect((await event).errorOrNull?.code, MessagingErrorCode.unknown);
    });
  });

  group('the payload', () {
    Future<MessagingResult<FireMessage<T>>> receive<T>(
      Map<String, dynamic> data,
      T Function(Map<String, String> data) decode,
    ) {
      final event = messaging.watchForeground(decode).first;
      receiveInForeground(RemoteMessage(messageId: 'id-1', data: data));
      return event;
    }

    test('can be read by a fromJson', () async {
      final event = await receive({'chat': 'c1'}, _Push.fromJson);

      expect(event.dataOrNull?.payload.chat, 'c1');
    });

    test('is text only: other values are JSON, and null is left out', () async {
      final event = await receive({
        'text': 'a',
        'number': 1,
        'list': [1, 'b'],
        'nothing': null,
      }, (data) => data);

      expect(event.dataOrNull?.payload, {
        'text': 'a',
        'number': '1',
        'list': '[1,"b"]',
      });
    });

    test('that does not fit is a failure with the id, not the data', () async {
      final event = await receive({'secret': 's1'}, _Push.fromJson);

      final error = event.errorOrNull!;
      expect(error.code, MessagingErrorCode.parse);
      expect(error.cause, isA<TypeError>());
      expect(error.stackTrace, isNotNull);
      expect('$error', allOf(contains('id-1'), isNot(contains('s1'))));
      expect(reported, [error]);
    });

    test('that JSON cannot have is a failure too', () async {
      final event = await receive({'odd': Object()}, (data) => data);

      expect(event.errorOrNull?.code, MessagingErrorCode.parse);
    });
  });

  test('has the title, the text and the image of every platform', () {
    FireMessage<void> messageWith({
      AndroidNotification? android,
      AppleNotification? apple,
      WebNotification? web,
    }) => FireMessage(
      payload: null,
      nativeMessage: RemoteMessage(
        notification: RemoteNotification(
          title: 'Title',
          body: 'Text',
          android: android,
          apple: apple,
          web: web,
        ),
      ),
    );

    expect(messageWith().title, 'Title');
    expect(messageWith().body, 'Text');
    expect(messageWith().imageUrl, isNull);
    for (final message in [
      messageWith(android: const AndroidNotification(imageUrl: 'image')),
      messageWith(apple: const AppleNotification(imageUrl: 'image')),
      messageWith(web: const WebNotification(image: 'image')),
    ]) {
      expect(message.imageUrl, 'image');
    }
  });

  test('without a notification it has only the payload', () {
    const message = FireMessage(
      payload: 1,
      nativeMessage: RemoteMessage(messageId: 'id-1'),
    );

    expect(message.title, isNull);
    expect(message.body, isNull);
    expect(message.imageUrl, isNull);
    expect('$message', 'FireMessage<int>(id-1)');
  });

  test('a config that cannot work is rejected', () {
    expect(
      () => WonzyMessaging(
        StubMessaging(),
        config: const MessagingConfig(timeout: Duration.zero),
      ),
      throwsArgumentError,
    );
  });
}
