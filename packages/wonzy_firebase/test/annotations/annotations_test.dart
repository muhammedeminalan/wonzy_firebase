import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/annotations/annotations.dart';

@FireCollection('clubs/{clubId}/posts', softDelete: true, accessor: 'clubPosts')
class _Post {
  const _Post({
    @FireId() required this.slug,
    @FireField(name: 'like_count') this.likes = 0,
    this.pattern,
  });

  final String slug;

  final int likes;

  @FireField(ignore: true)
  final RegExp? pattern;
}

@FireModel()
class _Address {
  const _Address();
}

void main() {
  test('annotations are allowed where the documentation uses them', () {
    final post = _Post(slug: 'a', likes: 1, pattern: RegExp('a'));

    expect((post.slug, post.likes, post.pattern), ('a', 1, RegExp('a')));
    expect(const _Address(), same(const _Address()));
  });

  test('a collection has no soft delete and no accessor by default', () {
    const collection = FireCollection('clubs');

    expect(collection.path, 'clubs');
    expect(collection.softDelete, isFalse);
    expect(collection.accessor, isNull);
  });

  test('a collection keeps what it was given', () {
    const collection = FireCollection(
      'clubs/{clubId}/posts',
      softDelete: true,
      accessor: 'clubPosts',
    );

    expect(collection.path, 'clubs/{clubId}/posts');
    expect(collection.softDelete, isTrue);
    expect(collection.accessor, 'clubPosts');
  });

  test('a field keeps its name and is stored by default', () {
    const field = FireField();

    expect(field.name, isNull);
    expect(field.ignore, isFalse);
  });

  test('a field keeps what it was given', () {
    const field = FireField(name: 'like_count', ignore: true);

    expect(field.name, 'like_count');
    expect(field.ignore, isTrue);
  });
}
