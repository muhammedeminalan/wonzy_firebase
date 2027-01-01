import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';

import 'support/messaging_stubs.dart';

typedef _Event = MessagingResult<FireMessage<String>>;

String _id(Map<String, String> data) => data['id']!;

/// The id of a message, or the code of a failure.
String _text(_Event event) => event.fold(
  onSuccess: (data) => data.payload,
  onFailure: (e) => e.code.name,
);

void main() {
  late StubMessaging sdk;
  late WonzyMessaging messaging;
  late List<String> heard;

  /// The start of an app, which [initial] has opened.
  void start({RemoteMessage? initial}) {
    sdk = StubMessaging()..initialMessage = () async => initial;
    messaging = WonzyMessaging(sdk);
    heard = [];
  }

  StreamSubscription<_Event> listen() {
    // The streams of the SDK are static, so the listener of an earlier test
    // hears this one too. It keeps its own list.
    final own = heard;
    return messaging.watchOpened(_id).listen((event) => own.add(_text(event)));
  }

  setUp(start);

  test('has the message that started the app, and every later one', () async {
    start(initial: message('first'));
    listen();
    await pumpEventQueue();

    openFromBackground(message('second'));
    openFromBackground(message('third'));
    await pumpEventQueue();

    expect(heard, ['first', 'second', 'third']);
  });

  test('keeps everything until somebody listens', () async {
    start(initial: message('first'));
    await pumpEventQueue();
    openFromBackground(message('second'));
    await pumpEventQueue();

    listen();
    await pumpEventQueue();

    expect(heard, ['first', 'second']);
  });

  test('says nothing when the app was started without a message', () async {
    listen();
    await pumpEventQueue();

    expect(heard, isEmpty);
  });

  group('a message that the SDK tells twice comes once', () {
    test('first as an event, then as the initial message', () async {
      // Android: getInitialMessage() returns the last message that was opened.
      final answer = Completer<RemoteMessage?>();
      sdk = StubMessaging()..initialMessage = () => answer.future;
      messaging = WonzyMessaging(sdk);
      listen();

      openFromBackground(message('a'));
      await pumpEventQueue();
      answer.complete(message('a'));
      await pumpEventQueue();

      expect(heard, ['a']);
    });

    test('first as the initial message, then as an event', () async {
      start(initial: message('a'));
      listen();
      await pumpEventQueue();

      openFromBackground(message('a'));
      await pumpEventQueue();

      expect(heard, ['a']);
    });

    test('also while nobody listens', () async {
      start(initial: message('a'));
      await pumpEventQueue();
      openFromBackground(message('a'));
      await pumpEventQueue();
      listen();
      await pumpEventQueue();

      expect(heard, ['a']);
    });
  });

  test('messages without an id are all different', () async {
    listen();
    const noId = RemoteMessage(data: {'id': 'x'});
    openFromBackground(noId);
    openFromBackground(noId);
    await pumpEventQueue();

    expect(heard, ['x', 'x']);
  });

  test('a slow answer about the start does not hold up later ones', () async {
    final answer = Completer<RemoteMessage?>();
    sdk = StubMessaging()..initialMessage = () => answer.future;
    messaging = WonzyMessaging(sdk);
    listen();

    openFromBackground(message('later'));
    await pumpEventQueue();
    expect(heard, ['later']);

    answer.complete(message('first'));
    await pumpEventQueue();
    expect(heard, ['later', 'first']);
  });

  group('a listener that comes back', () {
    test('does not hear a message again', () async {
      start(initial: message('a'));
      final subscription = listen();
      await pumpEventQueue();
      await subscription.cancel();

      listen();
      await pumpEventQueue();

      expect(heard, ['a']);
    });

    test('gets what was opened in between', () async {
      await listen().cancel();
      openFromBackground(message('between'));
      await pumpEventQueue();

      listen();
      await pumpEventQueue();

      expect(heard, ['between']);
    });
  });

  test('first takes one message and leaves the others', () async {
    start(initial: message('a'));
    await pumpEventQueue();
    openFromBackground(message('b'));
    openFromBackground(message('c'));
    await pumpEventQueue();

    expect(_text(await messaging.watchOpened(_id).first), 'a');
    expect(_text(await messaging.watchOpened(_id).first), 'b');
    listen();
    await pumpEventQueue();

    expect(heard, ['c']);
  });

  test('a cancel before the first event loses nothing', () async {
    start(initial: message('a'));
    await pumpEventQueue();

    unawaited(listen().cancel());
    await pumpEventQueue();
    expect(heard, isEmpty);

    listen();
    await pumpEventQueue();
    expect(heard, ['a']);
  });

  test('messages wait while the listener is paused', () async {
    final subscription = listen()..pause();
    openFromBackground(message('a'));
    openFromBackground(message('b'));
    await pumpEventQueue();
    expect(heard, isEmpty);

    // What was not handed over is there for the next one.
    await subscription.cancel();
    final resume = Completer<void>();
    listen().pause(resume.future);
    await pumpEventQueue();
    expect(heard, isEmpty);

    resume.complete();
    await pumpEventQueue();
    expect(heard, ['a', 'b']);
  });

  test('a listener that pauses after each message gets them all', () async {
    start(initial: message('a'));
    await pumpEventQueue();
    openFromBackground(message('b'));
    await pumpEventQueue();

    final seen = <String>[];
    await for (final event in messaging.watchOpened(_id)) {
      seen.add(_text(event));
      await pumpEventQueue();
      if (seen.length == 2) break;
    }

    expect(seen, ['a', 'b']);
  });

  group('a second listener', () {
    test('takes the place of the first one, whose stream ends', () async {
      var isDone = false;
      messaging
          .watchOpened(_id)
          .listen(
            (event) => fail('The first listener got $event.'),
            onDone: () => isDone = true,
          );

      listen();
      openFromBackground(message('a'));
      await pumpEventQueue();

      expect(heard, ['a']);
      expect(isDone, isTrue);
    });

    test('stays when the first one is cancelled after that', () async {
      // Flutter creates the state of a new page before it disposes the old one.
      final old = messaging.watchOpened(_id).listen((_) {});
      listen();
      await old.cancel();

      openFromBackground(message('a'));
      await pumpEventQueue();

      expect(heard, ['a']);
    });

    test('can start inside of the first one', () async {
      start(initial: message('a'));
      await pumpEventQueue();
      openFromBackground(message('b'));
      await pumpEventQueue();

      final first = <String>[];
      messaging.watchOpened(_id).listen((event) {
        first.add(_text(event));
        listen();
      });
      await pumpEventQueue();

      expect(first, ['a']);
      expect(heard, ['b']);
    });

    test('does not take messages away through another object', () async {
      start(initial: message('a'));
      await pumpEventQueue();
      final other = WonzyMessaging(sdk);
      openFromBackground(message('b'));
      await pumpEventQueue();

      final events = <String>[];
      other.watchOpened(_id).listen((event) => events.add(_text(event)));
      await pumpEventQueue();

      expect(events, ['a', 'b']);
    });
  });

  group('errors', () {
    test(
      'data that does not fit is an event, and the stream goes on',
      () async {
        listen();
        openFromBackground(const RemoteMessage(messageId: '1'));
        openFromBackground(message('b'));
        await pumpEventQueue();

        expect(heard, ['parse', 'b']);
      },
    );

    test('of the SDK do not wait for the next message', () async {
      listen();
      FirebaseMessagingPlatform.onMessageOpenedApp.addError(StateError('no'));
      await pumpEventQueue();

      expect(heard, ['unknown']);
    });

    test('of the SDK are events, and wait like messages', () async {
      sdk = StubMessaging()
        ..initialMessage = () async =>
            throw FirebaseException(plugin: 'firebase_messaging', code: 'odd');
      messaging = WonzyMessaging(sdk);
      await pumpEventQueue();
      FirebaseMessagingPlatform.onMessageOpenedApp.addError(StateError('no'));
      openFromBackground(message('a'));
      await pumpEventQueue();

      listen();
      await pumpEventQueue();

      expect(heard, ['unknown', 'unknown', 'a']);
    });
  });

  group('asks again after a first message', () {
    Future<int> callsOn(
      TargetPlatform platform, {
      RemoteMessage? initial,
    }) async {
      runOn(platform);
      start(initial: initial);
      listen();
      await pumpEventQueue();
      return sdk.initialCalls;
    }

    test('on Android, so that it is deleted there', () async {
      expect(await callsOn(TargetPlatform.android, initial: message('a')), 2);
      expect(heard, ['a']);
    });

    test('not on iOS, and not when there was none', () async {
      expect(await callsOn(TargetPlatform.iOS, initial: message('a')), 1);
      expect(await callsOn(TargetPlatform.android), 1);
    });
  });

  test('does not ask for a first message where there is none', () async {
    for (final platform in [TargetPlatform.windows, TargetPlatform.linux]) {
      debugDefaultTargetPlatformOverride = platform;
      start(initial: message('a'));
      listen();
      await pumpEventQueue();
      debugDefaultTargetPlatformOverride = null;
      expect(heard, isEmpty, reason: platform.name);
    }

    runOnWeb();
    start(initial: message('a'));
    listen();
    await pumpEventQueue();
    expect(heard, isEmpty);
  });
}
