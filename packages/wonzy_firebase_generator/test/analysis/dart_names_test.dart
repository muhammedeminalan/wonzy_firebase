import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/analysis/dart_names.dart';

void main() {
  /// https://dart.dev/language/keywords, the words that are never a name, and
  /// the two that are none in an asynchronous function.
  const words =
      'assert await break case catch class const continue default do else enum '
      'extends false final finally for if in is new null rethrow return super '
      'switch this throw true try var void while with yield';

  test('no keyword is a name', () {
    expect(words.split(' ').where(isPublicDartName), isEmpty);
  });

  test('nothing else is a name but letters, digits and lines', () {
    expect(
      ['', '1a', '_a', r'a$', 'a-b', 'a b', 'ä'].where(isPublicDartName),
      isEmpty,
    );
  });

  test('words with a meaning in some places are names', () {
    const names = ['clubPosts', 'a1', 'a_b', 'get', 'set', 'on', 'show'];

    expect(names.where(isPublicDartName), names);
  });
}
