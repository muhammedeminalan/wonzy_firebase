import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_database/src/database_keys.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

Matcher _invalidAt(String? path) => throwsA(
  isA<DatabaseError>()
      .having((e) => e.code, 'code', DatabaseErrorCode.invalidArgument)
      .having((e) => e.path, 'path', path),
);

void main() {
  for (final key in ['a', '-Nx_1', 'a b', 'ö', '1', '~', '"']) {
    test('"$key" is a key', () => expect(isDatabaseKey(key), isTrue));
  }
  for (final key in [
    '',
    'a.b',
    'a#',
    r'$a',
    'a[',
    ']',
    'a/b',
    'a\nb',
    '\u0000',
    '\u001F',
    '\u007F',
  ]) {
    test('${Uri.encodeComponent(key)} is not a key', () {
      expect(isDatabaseKey(key), isFalse);
      expect(isDatabasePath('a/$key/b'), key == 'a/b');
    });
  }

  test('a path has at most 768 bytes, with one for the root', () {
    expect(isDatabasePath('a' * 767), isTrue);
    expect(isDatabasePath('a' * 768), isFalse);
    expect(isDatabasePath('ö' * 383), isTrue);
    expect(isDatabasePath('ö' * 384), isFalse);
  });

  test('a path has at most 32 keys', () {
    expect(isDatabasePath(List.filled(32, 'a').join('/')), isTrue);
    expect(isDatabasePath(List.filled(33, 'a').join('/')), isFalse);
  });

  group('fillPath', () {
    test('puts the keys into the path', () {
      expect(
        fillPath('rooms/{roomId}/messages/{id}', {'roomId': 'a', 'id': 'b'}),
        'rooms/a/messages/b',
      );
    });

    final wrong = {
      'a key that leads to another place': ('rooms/{id}', {'id': 'a/b'}),
      'a missing key': ('rooms/{id}', <String, String>{}),
      'a key that is not in the path': ('rooms', {'id': 'a'}),
      'an empty path': ('', <String, String>{}),
      'a path that starts with a slash': ('/rooms', <String, String>{}),
      'a path of the SDK itself': ('.info/connected', <String, String>{}),
    };
    for (final MapEntry(key: name, value: (path, keys)) in wrong.entries) {
      test('refuses $name', () {
        expect(() => fillPath(path, keys), throwsArgumentError);
      });
    }
  });

  group('checkValue', () {
    test('takes everything that the database stores', () {
      checkValue({
        'a': null,
        'b': true,
        'c': 1,
        'd': 1.5,
        'e': 'text with . and #',
        'f': [1, 'a', null],
        'g': <String, Object?>{},
        'at': {'.sv': 'timestamp'},
        'count': {
          '.sv': {'increment': 1},
        },
      }, 'a');
    });

    final wrong = {
      'NaN': ({'n': double.nan}, 'a/n'),
      'infinity': (double.infinity, 'a'),
      'a time': ({'at': DateTime(2026)}, 'a/at'),
      'a forbidden key': (
        {
          'b': {'c.d': 1},
        },
        'a/b',
      ),
      'a priority': ({'.priority': 1, 'b': 1}, 'a'),
      'a value of the server with something else': (
        {'.sv': 'timestamp', 'b': 1},
        'a',
      ),
      'a key that is not a text': ({1: 'x'}, 'a'),
      'a wrong value in a list': (
        {
          'list': [1, double.nan],
        },
        'a/list/1',
      ),
      'a key that makes the path too long': ({'b' * 766: 1}, 'a'),
    };
    for (final MapEntry(key: name, value: (value, path)) in wrong.entries) {
      test('refuses $name and says where', () {
        expect(() => checkValue(value, 'a'), _invalidAt(path));
      });
    }

    test('does not repeat a wrong key, which can be an address', () {
      expect(
        () => checkValue({'ada@example.com': true}, 'a'),
        throwsA(
          isA<DatabaseError>().having(
            (e) => '$e',
            'text',
            isNot(contains('ada')),
          ),
        ),
      );
    });

    test('says how to store a time', () {
      expect(
        () => checkValue(DateTime(2026), 'a'),
        throwsA(
          isA<DatabaseError>().having(
            (e) => e.message,
            'message',
            allOf(contains('DateTime'), contains('milliseconds')),
          ),
        ),
      );
    });
  });

  group('checkChanges', () {
    test('takes places that do not touch each other', () {
      checkChanges({'a/b': 1, 'a/bc': 2, 'd': null});
    });

    test('refuses nothing', () {
      expect(() => checkChanges({}, parent: 'a'), _invalidAt('a'));
    });

    test('refuses a path, and a value, that is wrong', () {
      expect(() => checkChanges({'b.c': 1}, parent: 'a'), _invalidAt('a/b.c'));
      expect(() => checkChanges({'/b': 1}), _invalidAt('/b'));
      expect(() => checkChanges({'b': double.nan}), _invalidAt('b'));
    });

    test('refuses a place inside of another one, near or far', () {
      expect(() => checkChanges({'a': 1, 'a/b': 2}), _invalidAt('a/b'));
      expect(() => checkChanges({'a/b/c/d': 1, 'a': 2}), _invalidAt('a/b/c/d'));
    });
  });
}
