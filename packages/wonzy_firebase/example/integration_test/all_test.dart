// Every file here is built as an app of its own, which takes a minute. So there
// is only this one, and it runs the tests of all others.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wonzy_firebase_example/firebase.dart';

import 'src/apps.dart';
import 'src/offline.dart';
import 'src/queries.dart';
import 'src/rules.dart';
import 'src/transactions.dart';
import 'src/values.dart';

Future<void> main() async {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late final FirebaseFirestore db;
  setUpAll(() async => db = await connectToEmulator());

  group('values', () => testValues(() => db));
  group('queries', () => testQueries(() => db));
  group('transactions', () => testTransactions(() => db));
  group('rules', () => testRules(() => db));
  group('offline', () => testOffline(() => db));
  group('apps', () => testApps(() => db));
}
