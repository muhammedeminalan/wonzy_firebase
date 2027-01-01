// An example prints what it does.
// ignore_for_file: avoid_print

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';

/// Delete this, and import the file that `flutterfire configure` writes.
abstract final class DefaultFirebaseOptions {
  static const currentPlatform = FirebaseOptions(
    apiKey: 'your api key',
    appId: 'your app id',
    messagingSenderId: 'your sender id',
    projectId: 'your project id',
  );
}

late final WonzyMessaging messaging;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  messaging = WonzyMessaging(
    FirebaseMessaging.instance,
    config: const MessagingConfig(webVapidKey: 'your public key'),
  );
  runApp(const App());
}

/// The `data` of the messages that the server of this app sends.
class Push {
  Push.fromJson(Map<String, dynamic> json) : chatId = json['chatId'] as String;

  final String chatId;
}

/// Shows the chat of the last notification that somebody opened.
class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  String _text = 'Tap to get notifications.';
  late final List<StreamSubscription<void>> _subscriptions;

  @override
  void initState() {
    super.initState();
    _subscriptions = [
      messaging.watchOpened(Push.fromJson).listen((event) {
        switch (event) {
          case FireSuccess(:final data):
            setState(() => _text = 'Chat ${data.payload.chatId}');
          case FireFailure(:final error):
            print('This message cannot be read: ${error.message}');
        }
      }),
      messaging.watchForeground(Push.fromJson).listen((event) {
        if (event case FireSuccess(:final data)) {
          print('${data.title}: ${data.body}');
        }
      }),
    ];
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }

  Future<void> _askForPermission() async {
    final result = await messaging.requestPermission();
    if (!mounted) return;
    setState(
      () => _text = switch (result.dataOrNull) {
        MessagingPermission.granted ||
        MessagingPermission.provisional => 'Notifications are on.',
        MessagingPermission.blocked =>
          'Turn notifications on here, or in the settings of your device.',
        MessagingPermission.denied ||
        MessagingPermission.notAsked ||
        null => 'You can turn them on later.',
      },
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _askForPermission,
      child: Center(child: Text(_text)),
    ),
  );
}
