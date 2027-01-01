import 'package:test/test.dart';

import '../support/generated.dart';
import '../support/sources.dart';

void main() {
  test('the class and the accessor of a collection', () async {
    final output = await generateClub('''
@FireCollection('clubs', softDelete: true)
class Club { const Club(this.name); final String name; }
''');

    expect(
      output,
      endsWith(r'''
/// The collection of [Club].
final class ClubCollection extends TypedSoftDeleteCollection<Club, ClubFields> {
  /// Creates the collection. A [cache] keeps single documents in memory.
  ClubCollection(super.fire, {super.cache})
    : super(
        path: 'clubs',
        fields: const ClubFields(),
        fromDoc: _$ClubFromDoc,
        toMap: _$ClubToMap,
      );
}

/// The accessor of [ClubCollection].
extension ClubWonzyFire on WonzyFire {
  /// The collection of [Club], without a cache in memory.
  ClubCollection get clubs => ClubCollection(this);
}
'''),
    );
  });

  test('a subcollection names the ids of its parents', () async {
    final output = await generateClub('''
@FireCollection('cities/{cityId}/clubs/{clubId}/posts', accessor: 'clubPosts')
class Post { const Post(this.text); final String text; }
''');

    expect(
      output,
      endsWith(r'''
/// The collection of [Post].
final class PostCollection extends TypedCollection<Post, PostFields> {
  /// Creates the collection. A [cache] keeps single documents in memory.
  ///
  /// Throws an [ArgumentError] when an id cannot be the id of a document.
  PostCollection(
    super.fire, {
    required String cityId,
    required String clubId,
    super.cache,
  }) : super(
         path: 'cities/{cityId}/clubs/{clubId}/posts',
         ids: {'cityId': cityId, 'clubId': clubId},
         fields: const PostFields(),
         fromDoc: _$PostFromDoc,
         toMap: _$PostToMap,
       );
}

/// The accessor of [PostCollection].
extension PostWonzyFire on WonzyFire {
  /// The collection of [Post], without a cache in memory.
  ///
  /// Throws an [ArgumentError] when an id cannot be the id of a document.
  PostCollection clubPosts({required String cityId, required String clubId}) =>
      PostCollection(this, cityId: cityId, clubId: clubId);
}
'''),
    );
  });

  test('the times are there when they are not the usual ones', () async {
    for (final times in ['created', 'updated', 'none']) {
      final output = await generateClub('''
@FireCollection('clubs', times: FireTimes.$times)
class Club { const Club(this.name); final String name; }
''');

      expect(
        output,
        contains('''
        toMap: _\$ClubToMap,
        times: FireTimes.$times,
      );
'''),
      );
    }
  });

  test('ids with the names of other parameters compile', () async {
    expect(
      await problemsOf({
        clubPath: clubLibrary(r'''
@FireCollection(r'a$b/{path}/b/{ids}/c/{fields}/d/{toMap}/posts')
class Post { const Post(this.text); final String text; }
'''),
      }),
      isEmpty,
    );
  });

  // The generator sees one library at a time, so the documentation of
  // `@FireCollection` says that Dart finds this clash.
  test('Dart reports the same accessor of two libraries', () async {
    String library(String name, String part) =>
        '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
part '$part';
@FireCollection('clubs/{clubId}/posts')
class $name { const $name(this.text); final String text; }
''';

    final problems = await problemsOf({
      'app|lib/post.dart': library('Post', 'post.g.dart'),
      'app|lib/other.dart': library('Other', 'other.g.dart'),
      'app|lib/use.dart': '''
import 'package:wonzy_firebase/wonzy_firebase.dart';
import 'other.dart';
import 'post.dart';
Object use(WonzyFire fire) => fire.posts(clubId: 'a');
''',
    });

    expect(problems, [
      allOf(
        startsWith('package:app/use.dart: '),
        contains('OtherWonzyFire'),
        contains('PostWonzyFire'),
      ),
    ]);
  });
}
