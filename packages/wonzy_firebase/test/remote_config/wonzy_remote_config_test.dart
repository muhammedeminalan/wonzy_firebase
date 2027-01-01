import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/remote_config.dart';

import '../support/remote_config_stubs.dart';

const _maxMembers = RemoteInt('max_members', defaultValue: 30);

List<Object?> _names(Map<String, Object?> json) => json['names']! as List;
const _clubs = RemoteJson<List<Object?>>(
  'clubs',
  decode: _names,
  defaultValue: [],
);

FirebaseException _pluginError(String code) =>
    FirebaseException(plugin: 'firebase_remote_config', code: code);

void main() {
  late StubRemoteConfigPlatform native;
  late List<RemoteConfigError> reported;
  late WonzyRemoteConfig config;

  setUp(() {
    native = StubRemoteConfigPlatform();
    reported = [];
    config = WonzyRemoteConfig(
      native.sdk(),
      options: RemoteConfigOptions(onUnexpectedError: reported.add),
    );
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('value', () {
    test('is the default until the server has one', () async {
      expect(config.value(_maxMembers), 30);

      await config.refresh();
      expect(config.value(_maxMembers), 30);

      native.server = {'max_members': '50'};
      expect(config.value(_maxMembers), 30);

      await config.refresh();
      expect(config.value(_maxMembers), 50);
      expect(reported, isEmpty);
    });

    test('is the default again when the console drops its value', () async {
      native.server = {'max_members': '50'};
      await config.refresh();
      native.server = {};
      await config.refresh();

      expect(config.value(_maxMembers), 30);
    });

    test('takes the default of the parameter, not one of the SDK', () {
      native.nativeDefaults = {'max_members': '7'};

      expect(config.value(_maxMembers), 30);
    });

    test('with the wrong type is the default, and is reported once', () async {
      native.server = {'max_members': 'many'};
      await config.refresh();

      expect(config.value(_maxMembers), 30);
      expect(config.value(_maxMembers), 30);

      final error = reported.single;
      expect(error.code, RemoteConfigErrorCode.invalidValue);
      expect(error.parameter, 'max_members');
      expect(error.message, 'not a whole number');
      expect(error.cause, isA<FormatException>());
      expect(error.stackTrace, isNotNull);
    });

    test('reports another wrong value again', () async {
      for (final text in ['many', 'few', 'many']) {
        native.server = {'max_members': text};
        await config.refresh();
        // Not a constant, as in a build method without `const`.
        // ignore: prefer_const_constructors
        config.value(RemoteInt('max_members', defaultValue: 30));
      }

      expect(reported, hasLength(2));
    });

    test('is right again after the console was corrected', () async {
      native.server = {'max_members': 'many'};
      await config.refresh();
      config.value(_maxMembers);
      native.server = {'max_members': '40'};
      await config.refresh();

      expect(config.value(_maxMembers), 40);
    });

    test('is one model until it changes', () async {
      native.server = {'clubs': '{"names": ["chess"]}'};
      await config.refresh();

      final first = config.value(_clubs);
      expect(first, ['chess']);
      expect(config.value(_clubs), same(first));

      native.server = {'clubs': '{"names": ["go"]}'};
      await config.refresh();
      expect(config.value(_clubs), ['go']);
    });

    test('can be read as two types', () async {
      const asText = RemoteString('max_members', defaultValue: '');
      native.server = {'max_members': '50'};
      await config.refresh();

      expect(config.value(_maxMembers), 50);
      expect(config.value(asText), '50');
    });

    test('says what decode threw', () async {
      native.server = {'clubs': '{"names": 1}'};
      await config.refresh();

      expect(config.value(_clubs), isEmpty);
      expect(reported.single.message, contains('is not a subtype of'));
    });

    test('with the wrong type is decoded only once', () async {
      var count = 0;
      final parameter = RemoteJson<int>(
        'clubs',
        decode: (_) => throw StateError('${++count}'),
        defaultValue: 0,
      );
      native.server = {'clubs': '{}'};
      await config.refresh();

      expect(config.value(parameter), 0);
      expect(config.value(parameter), 0);
      expect(count, 1);
    });

    test('with the wrong type is reported for each way to read it', () async {
      native.server = {'max_members': 'many'};
      await config.refresh();

      config
        ..value(_maxMembers)
        ..value(const RemoteBool('max_members', defaultValue: false));

      expect(reported.map((error) => error.message), [
        'not a whole number',
        'not a boolean',
      ]);
    });

    test('is the default when the SDK cannot be asked', () {
      final cause = _pluginError('forbidden');
      native.onRead = () => throw cause;

      expect(config.value(_maxMembers), 30);
      expect(config.value(_maxMembers), 30);

      final error = reported.single;
      expect(error.code, RemoteConfigErrorCode.permissionDenied);
      expect(error.cause, same(cause));
      expect(error.stackTrace, isNotNull);
    });

    test('works when nobody listens to the errors', () async {
      config = WonzyRemoteConfig(native.sdk());
      native.server = {'max_members': 'many'};
      await config.refresh();

      expect(config.value(_maxMembers), 30);
    });

    test('survives a listener that throws', () async {
      for (final listener in <void Function(RemoteConfigError)>[
        (_) => throw StateError('now'),
        (_) async => throw StateError('later'),
      ]) {
        config = WonzyRemoteConfig(
          native.sdk(),
          options: RemoteConfigOptions(onUnexpectedError: listener),
        );
        native.server = {'max_members': 'many'};
        await config.refresh();

        expect(config.value(_maxMembers), 30);
        await pumpEventQueue();
      }
    });
  });
}
