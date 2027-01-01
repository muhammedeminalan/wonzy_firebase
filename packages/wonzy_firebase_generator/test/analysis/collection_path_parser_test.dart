import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/analysis/collection_path_parser.dart';

void main() {
  test('a top-level collection has no parent ids', () {
    final path = parseCollectionPath('clubs');

    expect(path.template, 'clubs');
    expect(path.parentIds, isEmpty);
  });

  test('a subcollection names the ids of its parents in order', () {
    final path = parseCollectionPath('cities/{cityId}/clubs/{clubId}/posts');

    expect(path.template, 'cities/{cityId}/clubs/{clubId}/posts');
    expect(path.parentIds, ['cityId', 'clubId']);
  });

  test('a parent document can be fixed', () {
    expect(parseCollectionPath('app/settings/flags').parentIds, isEmpty);
  });

  const slash = 'has an empty part: remove the extra slash';
  const document =
      'belongs to a document: a collection has an odd number of parts';
  const messages = {
    '': 'is empty',
    '/': slash,
    '/clubs': slash,
    'clubs/': slash,
    'clubs//posts': slash,
    'clubs/{clubId}': document,
    'clubs/a/posts/b': document,
    '{clubs}':
        'has `{clubs}` in the place of a collection, which needs a fixed name',
    'clubs/a/{posts}':
        'has `{posts}` in the place of a collection, which needs a fixed name',
    'clubs/{}/posts': 'contains `{}`, which is not a Dart name between braces',
    'clubs/{/posts': 'contains `{`, which is not a Dart name between braces',
    'clubs/{1a}/posts':
        'contains `{1a}`, which is not a Dart name between braces',
    'clubs/{_id}/posts':
        'contains `{_id}`, which is not a Dart name between braces',
    'clubs/{class}/posts':
        'contains `{class}`, which is not a Dart name between braces',
    'clubs/a-{id}/posts':
        'contains `a-{id}`, which is not a Dart name between braces',
    'clubs/{cache}/posts':
        'contains `{cache}`, which is the name of another parameter of the '
        'generated class',
    'clubs/{fire}/posts':
        'contains `{fire}`, which is the name of another parameter of the '
        'generated class',
    'a/{id}/b/{id}/c': 'contains `{id}` twice',
    'clubs/./posts': 'contains `.`, which Firestore does not allow',
    'clubs/../posts': 'contains `..`, which Firestore does not allow',
    '__clubs__': 'contains `__clubs__`, which Firestore does not allow',
  };
  for (final MapEntry(key: path, value: message) in messages.entries) {
    test('the path "$path" is rejected', () {
      expect(
        () => parseCollectionPath(path),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            message,
          ),
        ),
      );
    });
  }
}
