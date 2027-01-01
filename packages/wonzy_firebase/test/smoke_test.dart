import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

void main() {
  test('compiles next to the supported cloud_firestore', () {
    const options = GetOptions(
      serverTimestampBehavior: ServerTimestampBehavior.estimate,
    );

    expect(options.source, Source.serverAndCache);
    expect(options.serverTimestampBehavior, ServerTimestampBehavior.estimate);
  });

  test('the main library exports the core', () {
    const FireResult<int, FireError> result = FireSuccess(1);

    expect(result.isSuccess, isTrue);
  });
}
