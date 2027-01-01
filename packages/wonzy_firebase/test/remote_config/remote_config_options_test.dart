import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/remote_config.dart';
import 'package:wonzy_firebase/src/remote_config/remote_config_options.dart'
    show sdkTimeoutOf;

import '../support/remote_config_stubs.dart';

void main() {
  WonzyRemoteConfig create(RemoteConfigOptions options) =>
      WonzyRemoteConfig(StubRemoteConfigPlatform().sdk(), options: options);

  test('options that cannot work are thrown at once', () {
    for (final options in const [
      RemoteConfigOptions(timeout: Duration(milliseconds: 999)),
      RemoteConfigOptions(minimumFetchInterval: Duration(seconds: -1)),
    ]) {
      expect(() => create(options), throwsArgumentError);
    }
  });

  test('on the web the limit of the SDK ends before the one of a refresh', () {
    for (final (timeout, expected) in const [
      (Duration(seconds: 15), Duration(seconds: 14)),
      (Duration(seconds: 2), Duration(seconds: 1)),
      // The SDK takes less than a second as 60.
      (Duration(milliseconds: 1999), Duration(milliseconds: 1999)),
    ]) {
      expect(sdkTimeoutOf(timeout, isWeb: true), expected);
      expect(sdkTimeoutOf(timeout, isWeb: false), timeout);
    }
  });

  test('the smallest options work', () async {
    const options = RemoteConfigOptions(
      timeout: Duration(seconds: 1),
      minimumFetchInterval: Duration.zero,
    );

    expect((await create(options).refresh()).isSuccess, isTrue);
  });
}
