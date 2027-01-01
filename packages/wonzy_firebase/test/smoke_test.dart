import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

@FireCollection('clubs')
class _Club {
  const _Club(this.slug, this.address);

  @FireId()
  final String slug;
  @FireField(name: 'location')
  final _Address address;
}

@FireModel()
class _Address {
  const _Address();
}

@wonzyCodegenV1
_Club _generated() => const _Club('chess', _Address());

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

  test('the main library exports the annotations and the codegen version', () {
    final club = _generated();

    expect((club.slug, club.address), ('chess', const _Address()));
  });
}
