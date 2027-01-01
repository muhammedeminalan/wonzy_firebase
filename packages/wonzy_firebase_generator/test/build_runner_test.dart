// It needs the packages of an app, `dart run` and some time.
@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:test/test.dart';

/// An app outside of this workspace, with the other generators that models
/// often have. They are no dependencies of this package.
const _pubspec = '''
name: app
publish_to: none
environment: {sdk: ^3.10.0}
dependencies:
  flutter: {sdk: flutter}
  freezed_annotation: ^3.1.0
  json_annotation: ^4.9.0
  wonzy_firebase: {path: "PACKAGES/wonzy_firebase"}
dev_dependencies:
  build_runner: ^2.7.0
  freezed: ">=3.2.0 <5.0.0"
  json_serializable: ^6.11.0
  very_good_analysis: ^10.1.0
  wonzy_firebase_generator: {path: "PACKAGES/wonzy_firebase_generator"}

# Not on pub.dev in the version of this checkout.
dependency_overrides:
  wonzy_firebase_core: {path: "PACKAGES/wonzy_firebase_core"}
''';

const _files = {
  'analysis_options.yaml': '''
include: package:very_good_analysis/analysis_options.yaml
linter:
  rules:
    public_member_api_docs: false
''',
  'lib/event.dart': r'''
import 'package:app/venue.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'event.freezed.dart';
part 'event.g.dart';

@freezed
@FireCollection('events', softDelete: true)
abstract class Event with _$Event {
  const factory Event({
    required String id,
    required String title,
    required Venue venue,
    @FireField(name: 'guest_names') @Default(<String>[]) List<String> guests,
    DateTime? createdAt,
  }) = _Event;

  factory Event.fromJson(Map<String, dynamic> json) => _$EventFromJson(json);
}
''',
  'lib/venue.dart': r'''
import 'package:app/address.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'venue.freezed.dart';
part 'venue.g.dart';

@freezed
@FireModel()
abstract class Venue with _$Venue {
  const factory Venue({
    required String city,
    @Default(0) int seats,
    Address? address,
  }) = _Venue;

  factory Venue.fromJson(Map<String, dynamic> json) => _$VenueFromJson(json);
}
''',
  'lib/address.dart': r'''
import 'package:json_annotation/json_annotation.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'address.g.dart';

@JsonSerializable()
@FireModel()
class Address {
  const Address({required this.street});

  factory Address.fromJson(Map<String, dynamic> json) =>
      _$AddressFromJson(json);

  final String street;

  Map<String, dynamic> toJson() => _$AddressToJson(this);
}
''',
  'lib/ticket.dart': r'''
import 'package:json_annotation/json_annotation.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'ticket.g.dart';

@JsonSerializable()
@FireCollection('events/{eventId}/tickets')
class Ticket {
  const Ticket({required this.id, required this.cents});

  factory Ticket.fromJson(Map<String, dynamic> json) => _$TicketFromJson(json);

  final String id;
  final int cents;

  Map<String, dynamic> toJson() => _$TicketToJson(this);
}
''',
  'lib/use.dart': '''
import 'package:app/event.dart';
import 'package:app/ticket.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

Future<Object?> use(WonzyFire fire, Map<String, dynamic> json) async {
  final event = Event.fromJson(json).copyWith(title: 'Chess');
  final added = await fire.events.add(event);
  final updated = await fire
      .tickets(eventId: event.id)
      .update('a', (t) => [t.cents.increment(1)]);
  final events = await fire.events
      .where((e) => e.venue.city.isEqualTo(event.venue.city))
      .getList();
  return [
    added,
    updated,
    events,
    event.toJson(),
    Ticket.fromJson(json).toJson(),
  ];
}
''',
  'firestore.rules': '''
// wonzy:begin tickets
// wonzy:end tickets
// wonzy:begin events
// wonzy:end events
''',
};

void main() {
  final app = Directory.systemTemp.createTempSync('wonzy_firebase_generator');
  tearDownAll(() => app.deleteSync(recursive: true));

  File file(String path) => File('${app.path}/$path');

  Future<void> dart(List<String> arguments, {int exitsWith = 0}) async {
    final ProcessResult(:exitCode, :stdout, :stderr) = await Process.run(
      Platform.resolvedExecutable,
      arguments,
      workingDirectory: app.path,
    );
    final output = 'dart ${arguments.join(' ')}\n$stdout$stderr';
    expect(exitCode, exitsWith, reason: output);
  }

  Future<void> build() => dart(['run', 'build_runner', 'build']);

  /// The `.g.dart` files that a build writes after [change] in [path].
  Future<List<String>> writtenAfter(
    String path,
    String Function(String source) change,
  ) async {
    final outputs = [
      for (final entity in Directory('${app.path}/lib').listSync())
        if (entity is File && entity.path.endsWith('.g.dart')) entity,
    ];
    final before = DateTime(2000);
    for (final output in outputs) {
      output.setLastModifiedSync(before);
    }
    final source = file(path).readAsStringSync();
    expect(change(source), isNot(source));
    file(path).writeAsStringSync(change(source));
    await build();
    return [
      for (final output in outputs)
        if (output.lastModifiedSync() != before) output.uri.pathSegments.last,
    ];
  }

  setUpAll(() async {
    final packages = Directory.current.parent.path.replaceAll(r'\', '/');
    Directory('${app.path}/lib').createSync();
    final pubspec = _pubspec.replaceAll('PACKAGES', packages);
    for (final MapEntry(key: path, value: source) in {
      ..._files,
      'pubspec.yaml': pubspec,
    }.entries) {
      file(path).writeAsStringSync(source);
    }
    await dart(['pub', 'get']);
    await build();
  });

  test('works next to freezed and json_serializable', () async {
    await dart(['analyze', '--fatal-infos']);
    await dart(['format', '--output=none', '--set-exit-if-changed', 'lib']);
  });

  test('the rules command reads the same models', () async {
    const command = ['run', 'wonzy_firebase_generator:rules'];
    await dart([...command, '--file=firestore.rules', '--check'], exitsWith: 1);
    await dart([...command, '--file=firestore.rules']);

    expect(file('firestore.rules').readAsStringSync(), '''
// wonzy:begin tickets
function ticketsFields() { return ['cents', 'createdAt', 'updatedAt']; }
// wonzy:end tickets
// wonzy:begin events
function eventsFields() {
  return [
    'title',
    'venue',
    'guest_names',
    'createdAt',
    'updatedAt',
    'isDeleted',
    'deletedAt',
    'deletedBy'
  ];
}
// wonzy:end events
''');
  });

  test('a rebuild writes only the models that have changed', () async {
    expect(
      await writtenAfter(
        'lib/ticket.dart',
        (source) => source.replaceAll('cents', 'price'),
      ),
      ['ticket.g.dart'],
    );
    expect(
      await writtenAfter(
        'lib/venue.dart',
        (source) => source.replaceFirst('int seats', 'int chairs'),
      ),
      ['venue.g.dart'],
      reason: 'event.dart uses the model, but its output is the same',
    );
    expect(
      await writtenAfter('lib/event.dart', (source) => '// A note.\n$source'),
      isEmpty,
    );
  });

  test('a new limit reaches every document that contains the model', () async {
    expect(
      await writtenAfter(
        'lib/address.dart',
        (source) => source.replaceFirst('  final String', '''
  @NotEmpty()
  @MaxLength(40)
  final String'''),
      ),
      // event.dart does not even import address.dart.
      unorderedEquals(['address.g.dart', 'venue.g.dart', 'event.g.dart']),
    );
    // The test before this one broke use.dart.
    await dart(['analyze', '--fatal-infos', 'lib/event.g.dart']);
  });
}
