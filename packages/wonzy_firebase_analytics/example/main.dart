// Needs a Firebase project: run `flutterfire configure` in your app, and pass
// its options to `Firebase.initializeApp`.

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:wonzy_firebase_analytics/wonzy_firebase_analytics.dart';

/// Without parameters, a constant is enough.
const searchOpened = AnalyticsEvent('search_opened');

/// With parameters, the constructor says which ones there are.
final class ClubJoined extends AnalyticsEvent {
  ClubJoined({required String kind, required int members})
    : super('club_joined', {'kind': kind, 'members': members});
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  final analytics = WonzyAnalytics(FirebaseAnalytics.instance);
  runApp(ClubApp(analytics));
}

class ClubApp extends StatelessWidget {
  const ClubApp(this.analytics, {super.key});

  final WonzyAnalytics analytics;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFF0B57D0),
    builder: (_, _) => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: () => analytics.log(searchOpened),
          child: const Text('Search'),
        ),
        GestureDetector(
          onTap: () => analytics.log(ClubJoined(kind: 'chess', members: 12)),
          child: const Text('Join'),
        ),
      ],
    ),
  );
}
