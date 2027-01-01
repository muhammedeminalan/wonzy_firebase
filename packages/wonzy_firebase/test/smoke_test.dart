import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: unused_import, the library has no members yet
import 'package:wonzy_firebase/wonzy_firebase.dart';

void main()   {
  test('compiles next to the supported cloud_firestore', () {
    const options = GetOptions(
      serverTimestampBehavior: ServerTimestampBehavior.estimate,
    );

    expect(options.source, Source.serverAndCache);
    expect(options.serverTimestampBehavior, ServerTimestampBehavior.estimate);
  });
}
