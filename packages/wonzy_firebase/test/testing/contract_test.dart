import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/testing.dart';

import '../../example/integration_test/src/offline.dart';
import '../../example/integration_test/src/queries.dart';
import '../../example/integration_test/src/transactions.dart';
import '../../example/integration_test/src/values.dart';

/// The same tests run with the emulator and the SDK of a device, so the fake
/// cannot behave differently without one of them failing.
void main() {
  late FakeFirestore db;

  /// Like `match /short/{document}` in `example/firestore.rules`.
  FirestoreErrorCode? shortNamesOnly(FakeRequest request) {
    final isLong =
        request.path.contains('/short/') &&
        request.data != null &&
        '${request.data!['name']}'.length > 10;
    return isLong ? FirestoreErrorCode.permissionDenied : null;
  }

  setUp(() => db = FakeFirestore()..onRequest = shortNamesOnly);

  group('values', () => testValues(() => db));
  group('queries', () => testQueries(() => db));
  group('transactions', () => testTransactions(() => db));
  group('offline', () => testOffline(() => db));
}
