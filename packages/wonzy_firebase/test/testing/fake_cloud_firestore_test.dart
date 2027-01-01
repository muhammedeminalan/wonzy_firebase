import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/testing.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import '../support/club.dart';

void main() {
  test('says what is wrong next to fake_cloud_firestore', () async {
    FakeFirebaseFirestore();
    final clubs = CollectionRef<Club>(
      WonzyFire(FakeFirestore()),
      path: 'clubs',
      fromDoc: Club.fromDoc,
      toMap: (club) => club.toMap(),
    );

    final result = await clubs.add(const Club(name: 'Chess'));

    expect('${result.errorOrNull}', contains('fake_cloud_firestore'));
    expect('${result.errorOrNull?.cause}', contains('but not both'));
  });
}
