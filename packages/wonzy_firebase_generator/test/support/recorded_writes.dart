import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'app_package.dart';
import 'generated.dart';
import 'readme.dart';
import 'sources.dart';

/// An app with four collections, and what `wonzy_firebase` writes into them.
final class RecordedApp {
  RecordedApp._(this.directory, this.writes);

  /// The package of the app. Its `firestore.rules` has empty blocks, and
  /// conditions that use the lists, for all but the class of the README.
  final Directory directory;

  /// Every write in the order in which it was sent.
  final List<RecordedWrite> writes;

  /// Generates the code of the models and runs it in the real runtime, which
  /// needs Flutter. Only the SDK is replaced: it writes down what it gets.
  static Future<RecordedApp> record() async {
    final library = clubLibrary('$_models$readmeModel');
    final outputs = await generate({clubPath: library});
    final app = await createApp({
      'lib/club.dart': library,
      'lib/club.g.dart': outputs['app|lib/club.g.dart']!,
      'test/record_test.dart': _recorder,
      'firestore.rules': _rules,
    });
    // The workspace knows the packages that the recorder needs.
    final result = await Process.run(
      'flutter',
      ['test', '--no-pub', '${app.path}/test/record_test.dart'],
      workingDirectory: '../wonzy_firebase',
      environment: {'WRITES': '${app.path}/writes.json'},
      runInShell: true,
    );
    expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
    final json = File('${app.path}/writes.json').readAsStringSync();
    return RecordedApp._(app, [
      for (final write in jsonDecode(json) as List)
        RecordedWrite._(write as Map<String, dynamic>),
    ]);
  }
}

/// A write, in the language of the REST API of Firestore.
final class RecordedWrite {
  RecordedWrite._(this._json);

  final Map<String, dynamic> _json;

  /// The method of the collection, such as `add`.
  String get method => _json['method'] as String;

  /// The path of the document.
  String get path => _json['path'] as String;

  /// What the REST API calls a write, for a document at [name].
  ///
  /// [extra] is a field that the package does not write.
  Map<String, Object?> toRest(String name, {String? extra}) {
    final write = _json['write'] as Map<String, dynamic>;
    final update = write['update'] as Map<String, dynamic>;
    final mask = write['updateMask'] as Map<String, dynamic>?;
    return {
      ...write,
      'update': {
        'name': name,
        'fields': {
          ...update['fields'] as Map<String, dynamic>,
          ?extra: {'booleanValue': true},
        },
      },
      if (mask != null)
        'updateMask': {
          'fieldPaths': [...mask['fieldPaths'] as List, ?extra],
        },
    };
  }

  /// The top level names of the fields in this write.
  Set<String> get fields {
    final write = _json['write'] as Map<String, dynamic>;
    final update = write['update'] as Map<String, dynamic>;
    return {
      ...(update['fields'] as Map<String, dynamic>).keys,
      for (final name in _json['transformed'] as List) name as String,
    };
  }
}

/// Names that Security Rules have to escape, a field of each origin, a
/// collection without soft delete, and one without the time of a change.
const _models = r'''
@FireCollection('clubs', softDelete: true)
class Club {
  const Club({
    required this.id,
    required this.name,
    required this.home,
    this.memberCount = 0,
    this.site,
    this.motto,
    this.local = 0,
    this.createdAt,
  });

  final String id;
  final String name;
  final Address home;
  @FireField(name: 'member_count')
  final int memberCount;
  @FireField(name: 'web.site')
  final String? site;
  @FireField(name: r"club's \ $motto")
  final String? motto;
  @FireField(ignore: true)
  final int local;
  final DateTime? createdAt;
}

@FireModel()
class Address {
  const Address(this.city);
  final String city;
}

@FireCollection('clubs/{clubId}/posts', accessor: 'clubPosts')
class Post {
  const Post(this.text, {this.isDeleted = false});
  final String text;
  final bool isDeleted;
}

@FireCollection('clubs/{clubId}/log', times: FireTimes.created)
class Entry {
  const Entry(this.text);
  final String text;
}
''';

/// Who signed in, and which fields are protected, is not what these are about.
const _rules = '''
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // wonzy:begin clubs
    // wonzy:end clubs
    // wonzy:begin clubPosts
    // wonzy:end clubPosts
    // wonzy:begin log
    // wonzy:end log

    match /clubs/{club} {
      allow create, update:
        if request.resource.data.keys().hasOnly(clubsFields());

      match /posts/{post} {
        allow create, update:
          if request.resource.data.keys().hasOnly(clubPostsFields());
      }

      match /log/{entry} {
        allow create, update:
          if request.resource.data.keys().hasOnly(logFields());
      }
    }
  }
}
''';

const _recorder = r'''
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import '../lib/club.dart';

final _writes = <Map<String, Object?>>[];
var _method = '';

class _Firestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(path);
}

class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.path);

  @override
  final String path;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? id]) =>
      _Document('$path/${id ?? 'new'}');
}

class _Document extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  _Document(this.path);

  @override
  final String path;

  @override
  String get id => path.split('/').last;

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    expect(options, isNull);
    _record({
      for (final MapEntry(:key, :value) in data.entries) [key]: value,
    }, isUpdate: false);
  }

  @override
  Future<void> update(Map<Object, Object?> data) async => _record({
    for (final MapEntry(:key, :value) in data.entries)
      (key is FieldPath ? key.components : '$key'.split('.')): value,
  }, isUpdate: true);

  void _record(Map<List<String>, Object?> data, {required bool isUpdate}) {
    final transforms = {
      for (final MapEntry(:key, :value) in data.entries)
        if (value == FieldValue.serverTimestamp())
          key: {'setToServerValue': 'REQUEST_TIME'}
        else if (value == FieldValue.increment(1))
          key: {'increment': {'integerValue': '1'}},
    };
    final fields = <String, Object?>{};
    final mask = <String>[];
    data.forEach((path, value) {
      if (transforms.containsKey(path)) return;
      mask.add(_escape(path));
      var map = fields;
      for (final name in path.take(path.length - 1)) {
        final inner = <String, Object?>{};
        map[name] = {'mapValue': {'fields': inner}};
        map = inner;
      }
      map[path.last] = _value(value);
    });
    _writes.add({
      'method': _method,
      'path': path,
      'transformed': [for (final path in transforms.keys) path.first],
      'write': {
        'update': {'fields': fields},
        if (isUpdate) 'updateMask': {'fieldPaths': mask},
        if (isUpdate) 'currentDocument': {'exists': true},
        'updateTransforms': [
          for (final MapEntry(:key, :value) in transforms.entries)
            {'fieldPath': _escape(key), ...value},
        ],
      },
    });
  }
}

String _escape(List<String> path) => path
    .map((name) => name.replaceAll(r'\', r'\\').replaceAll('`', r'\`'))
    .map((name) => '`$name`')
    .join('.');

Object _value(Object? value) => switch (value) {
  null => {'nullValue': null},
  final bool value => {'booleanValue': value},
  final int value => {'integerValue': '$value'},
  final String value => {'stringValue': value},
  final Map<String, Object?> value => {
    'mapValue': {
      'fields': value.map((key, value) => MapEntry(key, _value(value))),
    },
  },
  _ => throw ArgumentError.value(value),
};

void main() {
  test('records', () async {
    final fire = WonzyFire(_Firestore());
    final posts = fire.clubPosts(clubId: 'a');
    final log = fire.log(clubId: 'a');
    final club = Club(
      id: 'a',
      name: 'Chess',
      home: const Address('Ankara'),
      site: 'example.com',
      motto: 'Check',
      local: 3,
      createdAt: DateTime.utc(1999),
    );
    final calls = {
      'add': () => fire.clubs.add(club),
      'set': () => fire.clubs.set('a', club),
      'update': () => fire.clubs.update('a', (c) => [
        c.name.set('Go'),
        c.home.city.set('Izmir'),
        c.memberCount.increment(1),
        c.site.set(null),
        c.motto.set('Atari'),
      ]),
      'softDelete': () => fire.clubs.softDelete('a', actorId: 'ada'),
      'restore': () => fire.clubs.restore('a'),
      'set a post': () => posts.set('p', const Post('Hello')),
      'update a post': () =>
          posts.update('p', (p) => [p.text.set('Bye'), p.isDeleted.set(true)]),
      'set an entry': () => log.set('e', const Entry('Hello')),
      'update an entry': () => log.update('e', (e) => [e.text.set('Bye')]),
      'set a user': () => fire.users.set('ada', const User(name: 'Ada')),
      'rename a user': () =>
          fire.users.update('ada', (u) => [u.name.set('Ada L.')]),
      'promote a user': () =>
          fire.users.update('ada', (u) => [u.role.set('admin')]),
      'softDelete a user': () =>
          fire.users.softDelete('ada', actorId: 'ada'),
    };
    for (final MapEntry(key: method, value: call) in calls.entries) {
      _method = method;
      final FireResult<Object?, FirestoreError> result = await call();
      expect(result.errorOrNull, isNull);
    }
    expect(_writes, hasLength(calls.length));
    File(Platform.environment['WRITES']!).writeAsStringSync(
      jsonEncode(_writes),
    );
  });
}
''';
