import 'dart:io';

import 'package:test/test.dart';

import 'support/generated.dart';

/// The models are part of the other package, where a test can run the output
/// with the real SDK and where the lints of this repository check it.
///
/// After a change on purpose, `UPDATE_GOLDENS=1 dart test test/golden_test.dart`
/// writes the files again. Read the diff.
void main() {
  const directory = 'test/codegen';
  File file(String name) => File('../wonzy_firebase/$directory/$name');

  test('the output in wonzy_firebase is up to date', () async {
    const names = [
      'design/club',
      'guides/club',
      'models/club',
      'models/club_post',
      'models/everything',
      'models/message',
      'models/movie',
      'models/movie_collection',
      'models/order',
      'models/place',
      'models/post',
      'models/profile',
      'models/review',
      'models/reviewer',
    ];
    final outputs = await generate({
      for (final name in names)
        'wonzy_firebase|$directory/$name.dart': file(
          '$name.dart',
        ).readAsStringSync(),
    });

    for (final name in names.map((name) => '$name.g.dart')) {
      final output = outputs['wonzy_firebase|$directory/$name'];
      if (Platform.environment['UPDATE_GOLDENS'] == '1') {
        file(name).writeAsStringSync(output!);
      }
      expect(output, file(name).readAsStringSync());
    }
  });
}
