import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/remote_config.dart';

import '../support/remote_config_stubs.dart';

const _maxMembers = RemoteInt('max_members', defaultValue: 30);
const _welcome = RemoteString('welcome', defaultValue: 'Hello');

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

  group('refresh', () {
    test('says whether something is new', () async {
      native.server = {'max_members': '50'};

      expect((await config.refresh()).dataOrNull, isTrue);
      expect((await config.refresh()).dataOrNull, isFalse);
    });

    test('sends the settings once, after the stored values', () async {
      await config.refresh();
      await config.refresh();

      expect(native.calls, [
        'ensureInitialized',
        'setConfigSettings',
        'fetch',
        'activate',
        'ensureInitialized',
        'fetch',
        'activate',
      ]);
      expect(native.sentSettings!.fetchTimeout, const Duration(seconds: 15));
      expect(
        native.sentSettings!.minimumFetchInterval,
        const Duration(hours: 12),
      );
    });

    test('sends the settings again when that failed', () async {
      native.onCall = (call) {
        if (call == 'setConfigSettings') throw _pluginError('unknown');
      };
      expect((await config.refresh()).isSuccess, isFalse);
      native.onCall = (_) {};
      await config.refresh();

      expect(native.sentSettings, isNotNull);
    });

    test('keeps the values when it fails', () async {
      native.server = {'max_members': '50'};
      await config.refresh();
      native
        ..server = {'max_members': '60'}
        ..onCall = (call) {
          if (call == 'fetch') throw _pluginError('network-error');
        };

      final error = (await config.refresh()).errorOrNull!;

      expect(error.code, RemoteConfigErrorCode.unavailable);
      expect(config.value(_maxMembers), 50);
      expect(reported, isEmpty);
    });

    test('fails when the values cannot be made active', () async {
      native.onCall = (call) {
        if (call == 'activate') throw _pluginError('unknown');
      };

      final error = (await config.refresh()).errorOrNull!;

      expect(error.code, RemoteConfigErrorCode.unknown);
      expect(reported.single, same(error));
    });

    test('shares one request between calls at the same time', () async {
      final results = await Future.wait([config.refresh(), config.refresh()]);

      expect(results.every((result) => result.isSuccess), isTrue);
      expect(native.calls.where((call) => call == 'fetch'), hasLength(1));
    });

    test('gives up after the time limit, and changes nothing later', () {
      fakeAsync((async) {
        final answer = Completer<void>();
        native
          ..server = {'max_members': '50'}
          ..onCall = (call) => call == 'fetch' ? answer.future : null;
        RemoteConfigResult<bool>? result;
        unawaited(config.refresh().then((value) => result = value));

        async.elapse(const Duration(seconds: 14, milliseconds: 999));
        expect(result, isNull);
        async.elapse(const Duration(milliseconds: 1));
        expect(result!.errorOrNull!.code, RemoteConfigErrorCode.timeout);

        answer.complete();
        async.flushMicrotasks();
        expect(native.calls, isNot(contains('activate')));
        expect(config.value(_maxMembers), 30);

        unawaited(config.refresh());
        async.flushMicrotasks();
        expect(config.value(_maxMembers), 50);
      });
    });

    test('gives up when activating never ends, and can be called again', () {
      fakeAsync((async) {
        final results = <RemoteConfigResult<bool>>[];
        native.onCall = (call) =>
            call == 'activate' ? Completer<void>().future : null;
        unawaited(config.refresh().then(results.add));
        async.elapse(const Duration(seconds: 15));
        expect(results.single.errorOrNull?.code, RemoteConfigErrorCode.timeout);

        native.onCall = (_) {};
        unawaited(config.refresh().then(results.add));
        async.flushMicrotasks();
        expect(results.last.isSuccess, isTrue);
      });
    });

    test('waits for the fetch that is still running after a timeout', () {
      fakeAsync((async) {
        final answer = Completer<void>();
        native
          ..server = {'max_members': '50'}
          ..onCall = (call) => call == 'fetch' ? answer.future : null;
        unawaited(config.refresh());
        async.elapse(const Duration(seconds: 15));

        RemoteConfigResult<bool>? result;
        unawaited(config.refresh().then((value) => result = value));
        async.elapse(const Duration(seconds: 5));
        expect(result, isNull);
        answer.complete();
        async.flushMicrotasks();

        expect(result!.dataOrNull, isTrue);
        expect(config.value(_maxMembers), 50);
        expect(native.calls.where((call) => call == 'fetch'), hasLength(1));
      });
    });

    group('while the SDK fetches for a live update', () {
      setUp(() {
        config = WonzyRemoteConfig(native.sdk(), clock: () => native.now);
      });

      for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
        test('is a failure on ${platform.name}', () async {
          debugDefaultTargetPlatformOverride = platform;
          expect((await config.refresh()).isSuccess, isTrue);

          native
            ..isBusy = true
            ..now = native.now.add(const Duration(hours: 12, seconds: 1));
          final error = (await config.refresh()).errorOrNull!;

          expect(error.code, RemoteConfigErrorCode.cancelled);
        });

        test('is a success on ${platform.name} with young values', () async {
          debugDefaultTargetPlatformOverride = platform;
          await config.refresh();

          // Inside of the minimum interval the SDK does not ask the server.
          native
            ..isBusy = true
            ..now = native.now.add(const Duration(hours: 12));

          expect((await config.refresh()).dataOrNull, isFalse);
        });
      }

      test('is a success on Android, which fetches again', () async {
        native.isBusy = true;

        expect((await config.refresh()).isSuccess, isTrue);
      });
    });
  });

  group('watchUpdates', () {
    test('has the new values when the event arrives', () async {
      final seen = <(Set<String>?, String)>[];
      final subscription = config.watchUpdates().listen(
        (event) => seen.add((event.dataOrNull, config.value(_welcome))),
      );
      await pumpEventQueue();

      native.publish({'welcome': 'Hi'});
      await pumpEventQueue();
      native.publish({'welcome': 'Hey', 'max_members': '5'});
      await pumpEventQueue();

      expect(seen, hasLength(2));
      expect(seen.first.$1, {'welcome'});
      expect(seen.first.$2, 'Hi');
      expect(seen.last.$1, {'welcome', 'max_members'});
      expect(seen.last.$2, 'Hey');
      await subscription.cancel();
      expect(native.updates.hasListener, isFalse);
    });

    test('goes on after an error', () async {
      final events = <RemoteConfigResult<Set<String>>>[];
      final subscription = config.watchUpdates().listen(events.add);
      await pumpEventQueue();

      native.updates.addError(
        PlatformException(code: 'firebase_remote_config'),
      );
      await pumpEventQueue();
      native
        ..onCall = ((call) => throw _pluginError('unknown'))
        ..publish({'welcome': 'Hi'});
      await pumpEventQueue();
      native
        ..onCall = ((_) {})
        ..publish({'welcome': 'Hey'});
      await pumpEventQueue();

      expect(events.map((event) => event.errorOrNull?.code), [
        RemoteConfigErrorCode.updatesUnavailable,
        RemoteConfigErrorCode.unknown,
        null,
      ]);
      expect(reported.single.code, RemoteConfigErrorCode.unknown);
      await subscription.cancel();
    });

    test('is a failure in a browser that has no storage', () async {
      native.onRead = () => throw StateError('indexed-db-unavailable');

      final events = await config.watchUpdates().toList();

      expect(events.single.errorOrNull?.code, RemoteConfigErrorCode.unknown);
    });

    test('can be listened to twice, also later', () async {
      final updates = config.watchUpdates();
      final first = updates.first;
      final second = updates.first;
      await pumpEventQueue();
      native.publish({'welcome': 'Hi'});
      expect((await first).dataOrNull, {'welcome'});
      expect((await second).dataOrNull, {'welcome'});

      final third = updates.first;
      await pumpEventQueue();
      native.publish({'max_members': '5'});
      expect((await third).dataOrNull, {'max_members'});
    });

    test('says when the platform has none', () async {
      for (final platform in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = platform;
        final events = <RemoteConfigResult<Set<String>>>[];
        var isDone = false;
        final subscription = config.watchUpdates().listen(
          events.add,
          onDone: () => isDone = true,
        );
        await pumpEventQueue();

        final hasUpdates = {
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        }.contains(platform);
        expect(isDone, !hasUpdates, reason: platform.name);
        expect(
          events.map((event) => event.errorOrNull?.code),
          hasUpdates ? isEmpty : [RemoteConfigErrorCode.unsupportedPlatform],
          reason: platform.name,
        );
        await subscription.cancel();
      }
    });
  });
}
