import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/written_fields.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

import '../support/analysis.dart';

Future<List<String>> _fieldsOf(
  String declarations, {
  Map<MetaField, String> renamed = const {},
}) async {
  final model = (await specsOf(declarations)).first;
  return writtenFields(model, model.collection!, renamed: renamed);
}

void main() {
  test('stored names, without the id and what is ignored', () async {
    expect(
      await _fieldsOf('''
@FireCollection('clubs')
class Club {
  const Club(this.id, this.memberCount, this.site, this.home, {this.local = 0});
  final String id;
  @FireField(name: 'member_count')
  final int memberCount;
  @FireField(name: 'web.site')
  final String site;
  final Address home;
  @FireField(ignore: true)
  final int local;
}

@FireModel()
class Address {
  const Address(this.city);
  final String city;
}
'''),
      ['member_count', 'web.site', 'home', 'createdAt', 'updatedAt'],
    );
  });

  const withMetaFields = '''
class Club {
  const Club(this.createdAt, this.isDeleted, this.name, this.deletedBy);
  final DateTime? createdAt;
  final bool isDeleted;
  final String name;
  final String? deletedBy;
}
''';

  test('soft delete adds its fields, each of them once', () async {
    expect(
      await _fieldsOf(
        "@FireCollection('clubs', softDelete: true) $withMetaFields",
      ),
      ['name', 'createdAt', 'updatedAt', 'isDeleted', 'deletedAt', 'deletedBy'],
    );
  });

  test('without soft delete its names are fields like any other', () async {
    expect(await _fieldsOf("@FireCollection('clubs') $withMetaFields"), [
      'isDeleted',
      'name',
      'deletedBy',
      'createdAt',
      'updatedAt',
    ]);
  });

  test('a time that nobody writes is not there', () async {
    expect(
      await _fieldsOf('''
@FireCollection('log', times: FireTimes.created)
class Entry {
  const Entry(this.text);
  final String text;
}
'''),
      ['text', 'createdAt'],
    );
  });

  test('a model can have a field with a name that was changed', () async {
    expect(
      await _fieldsOf(
        "@FireCollection('clubs') $withMetaFields",
        renamed: {
          MetaField.createdAt: 'created_at',
          MetaField.updatedAt: 'name',
          MetaField.deletedAt: 'not used',
        },
      ),
      ['createdAt', 'isDeleted', 'deletedBy', 'created_at', 'name'],
    );
  });
}
