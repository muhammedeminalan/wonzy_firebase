// Every file here is built as an app of its own, which takes a minute. So there
// is only this one, and it runs the tests of all others.
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wonzy_firebase_database_example/firebase.dart';

import 'src/offline.dart';
import 'src/pages.dart';
import 'src/queries.dart';
import 'src/transactions.dart';
import 'src/writes.dart';

Future<void> main() async {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late final FirebaseDatabase db;
  late final FirebaseDatabase other;
  setUpAll(() async {
    db = await connectToEmulator();
    other = await connectToEmulator(name: 'other');
    // The first connection can take longer than a test waits for a write.
    await Future.wait([
      db.ref('rooms/ready').set(true),
      other.ref('rooms/ready').set(true),
    ]);
  });

  group('writes', () => testWrites(() => db));
  group('queries', () => testQueries(() => db));
  group('pages', () => testPages(() => db));
  group('transactions', () => testTransactions(() => db, () => other));
  group('offline', () => testOffline(() => db, () => other));
}
