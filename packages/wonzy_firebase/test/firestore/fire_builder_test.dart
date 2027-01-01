import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';

void main() {
  late FakeFirebaseFirestore db;
  late WonzyFire fire;
  late List<FireCall> calls;

  setUp(() async {
    db = FakeFirebaseFirestore();
    calls = [];
    fire = WonzyFire(db, config: FireConfig(observer: calls.add));
    for (final (i, id) in ['a', 'b', 'c'].indexed) {
      await db.doc('clubs/$id').set({'rank': i});
    }
  });

  /// Made anew for every build, like the getters of the generator.
  CollectionRef<String> clubs() => CollectionRef(
    fire,
    path: 'clubs',
    fromDoc: (doc) => doc.id,
    toMap: (_) => {},
  );

  Widget list(FireQuery<String, DocFields> query, {Key? key}) => FireBuilder(
    key: key,
    query: query,
    builder: (_, clubs) => Text(switch (clubs) {
      null => 'loading',
      FireSuccess(:final data) => data.join(' '),
      FireFailure(:final error) => error.code.name,
    }, textDirection: TextDirection.ltr),
  );

  FireQuery<String, DocFields> from(int rank) =>
      clubs().where((f) => f['rank'].isGreaterThanOrEqualTo(rank));

  testWidgets('shows the documents and every change', (tester) async {
    await tester.pumpWidget(list(from(1)));
    expect(find.text('loading'), findsOne);
    await tester.pumpAndSettle();
    expect(find.text('b c'), findsOne);

    await db.doc('clubs/d').set({'rank': 3});
    await tester.pumpAndSettle();
    expect(find.text('b c d'), findsOne);
  });

  testWidgets('an equal query is not read again', (tester) async {
    await tester.pumpWidget(list(from(1)));
    await tester.pumpAndSettle();

    await tester.pumpWidget(list(from(1)));
    expect(find.text('b c'), findsOne);
    await tester.pumpAndSettle();
    expect(calls, hasLength(1));
  });

  testWidgets('another query starts anew', (tester) async {
    await tester.pumpWidget(list(from(1)));
    await tester.pumpAndSettle();

    await tester.pumpWidget(list(from(2)));
    // Not the documents of the other query.
    expect(find.text('loading'), findsOne);
    await tester.pumpAndSettle();
    expect(find.text('c'), findsOne);

    // Nobody listens to the first one any more.
    calls.clear();
    await db.doc('clubs/b').delete();
    await tester.pumpAndSettle();
    expect(calls.map((call) => call.documentCount), isEmpty);
  });

  testWidgets('another key tries again', (tester) async {
    await tester.pumpWidget(list(from(1), key: const ValueKey(1)));
    await tester.pumpAndSettle();
    await tester.pumpWidget(list(from(1), key: const ValueKey(2)));
    await tester.pumpAndSettle();

    expect(calls, hasLength(2));
  });

  testWidgets('shows a failure', (tester) async {
    await tester.pumpWidget(list(clubs().limit(0)));
    await tester.pumpAndSettle();

    expect(find.text('invalidArgument'), findsOne);
  });

  testWidgets('stops when it is removed', (tester) async {
    await tester.pumpWidget(list(from(1)));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    calls.clear();
    await db.doc('clubs/b').delete();
    await tester.pumpAndSettle();

    expect(calls, isEmpty);
  });
}
