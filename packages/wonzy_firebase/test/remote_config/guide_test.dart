// The code of doc/remote-config.md, compiled and run.

import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/remote_config.dart';

import '../support/remote_config_stubs.dart';
import '../support/snippets.dart';

const _guide = 'doc/remote-config.md';

enum AppTheme { light, dark }

final class Banner {
  const Banner({required this.title, required this.link});

  factory Banner.fromJson(Map<String, Object?> json) => Banner(
    title: json['title']! as String,
    link: Uri.parse(json['link']! as String),
  );

  final String title;
  final Uri link;
}

abstract final class Parameters {
  static const isChatOpen = RemoteBool('is_chat_open', defaultValue: false);
  static const maxMembers = RemoteInt('max_members', defaultValue: 30);
  static const fee = RemoteDouble('fee', defaultValue: 0.05);
  static const welcome = RemoteString('welcome', defaultValue: 'Hello');
  static const theme = RemoteEnum<AppTheme>(
    'theme',
    values: AppTheme.values,
    defaultValue: AppTheme.light,
  );
  static const banner = RemoteJson<Banner?>(
    'banner',
    decode: Banner.fromJson,
    defaultValue: null,
  );
}

void main() {
  late StubRemoteConfigPlatform native;
  late WonzyRemoteConfig config;

  setUp(() {
    native = StubRemoteConfigPlatform();
    config = WonzyRemoteConfig(native.sdk());
  });

  test('every block is in this file', () {
    expectSnippets(_guide, sources: ['test/remote_config/guide_test.dart']);
  });

  test('the example of the README', () {
    const maxMembers = RemoteInt('max_members', defaultValue: 30);

    final limit = config.value(maxMembers);

    expect(limit, 30);
  });

  test('the table has every code, and says which are unexpected', () {
    final guide = File(_guide).readAsStringSync();
    for (final code in RemoteConfigErrorCode.values) {
      final row = RegExp('\\| `${code.name}` \\|.*\\|(.*)\\|\n');
      expect(
        row.firstMatch(guide)?[1]?.trim(),
        RemoteConfigError(code).isUnexpected ? 'yes' : '',
        reason: code.name,
      );
    }
  });

  test('the code that needs an app gets as far as asking for it', () {
    void report(RemoteConfigError error, StackTrace? stackTrace) {}
    final asksForAnApp = throwsA(isA<FirebaseException>());

    expect(() {
      final config = WonzyRemoteConfig(FirebaseRemoteConfig.instance);
      return config;
    }, asksForAnApp);
    expect(() {
      final reporting = WonzyRemoteConfig(
        FirebaseRemoteConfig.instance,
        options: RemoteConfigOptions(
          onUnexpectedError: (error) => report(error, error.stackTrace),
        ),
      );
      return reporting;
    }, asksForAnApp);
    expect(() {
      final debugConfig = WonzyRemoteConfig(
        FirebaseRemoteConfig.instance,
        options: const RemoteConfigOptions(minimumFetchInterval: Duration.zero),
      );
      return debugConfig;
    }, asksForAnApp);
  });

  test('reads every type', () async {
    expect(config.value(Parameters.banner), isNull);

    native.server = {
      'is_chat_open': 'true',
      'max_members': '50',
      'fee': '0.1',
      'welcome': 'Hi',
      'theme': 'dark',
      'banner': '{"title": "New", "link": "https://example.com"}',
    };
    await config.refresh();

    final limit = config.value(Parameters.maxMembers);

    expect(limit, 50);
    expect(config.value(Parameters.isChatOpen), isTrue);
    expect(config.value(Parameters.fee), 0.1);
    expect(config.value(Parameters.welcome), 'Hi');
    expect(config.value(Parameters.theme), AppTheme.dark);
    expect(config.value(Parameters.banner)?.title, 'New');
    expect(config.value(Parameters.banner)?.link.host, 'example.com');
  });

  test('refreshes at the start', () async {
    var shown = 0;
    void showNewValues() => shown++;
    native.server = {'max_members': '50'};

    final result = await config.refresh();
    switch (result) {
      case FireSuccess(data: final isNew):
        if (isNew) showNewValues();
      case FireFailure():
        // The app goes on with the values that it has.
        break;
    }

    expect(shown, 1);
  });

  test('follows the console', () async {
    final shown = <AppTheme>[];
    void showNewValues() => shown.add(config.value(Parameters.theme));
    final lines = <String>[];
    void log(String line) => lines.add(line);

    final updates = config.watchUpdates().listen((event) {
      switch (event) {
        case FireSuccess(data: final names):
          if (names.contains(Parameters.theme.name)) showNewValues();
        case FireFailure(:final error):
          log('Live updates: $error');
      }
    });
    await pumpEventQueue();
    native.publish({'welcome': 'Hi'});
    await pumpEventQueue();
    native.publish({'theme': 'dark'});
    await pumpEventQueue();
    await updates.cancel();

    expect(shown, [AppTheme.dark]);
    expect(lines, isEmpty);
  });
}
