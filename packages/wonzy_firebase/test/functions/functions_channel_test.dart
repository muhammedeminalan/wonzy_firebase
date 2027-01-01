import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/functions.dart';

import '../support/functions_stubs.dart';

/// The channel of the plugin, with the format of its generated code: a list
/// with the answer, or with the code, the message and the details of an error.
const _channel = BasicMessageChannel<Object?>(
  'dev.flutter.pigeon.cloud_functions_platform_interface'
  '.CloudFunctionsHostApi.call',
  StandardMessageCodec(),
);

/// Runs the whole Dart part of the plugin, and answers as the native code does.
void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  tearDown(() => messenger.setMockDecodedMessageHandler(_channel, null));

  final functions = WonzyFunctions(
    FirebaseFunctions.instanceFor(app: StubApp('channel')),
  );
  final join = functions.callable<String, Map<String, Object?>>(
    'joinClub',
    encode: (clubId) => {'clubId': clubId},
    decode: (answer) => answer! as Map<String, Object?>,
  );

  test('the time limit reaches the native SDK', () async {
    Object? sent;
    messenger.setMockDecodedMessageHandler(_channel, (message) async {
      sent = message;
      return <Object?>[
        <Object?, Object?>{'place': 3},
      ];
    });

    final result = await join('chess');

    expect(result.dataOrNull, {'place': 3});
    final arguments = (sent! as List<Object?>).single! as Map<Object?, Object?>;
    expect(arguments['functionName'], 'joinClub');
    expect(arguments['region'], 'us-central1');
    expect(arguments['timeout'], 60000);
    expect(arguments['parameters'], {'clubId': 'chess'});
  });

  test('the code and the details of an HttpsError arrive', () async {
    messenger.setMockDecodedMessageHandler(
      _channel,
      (_) async => <Object?>[
        'firebase_functions',
        'The club is full.',
        <Object?, Object?>{
          'code': 'failed-precondition',
          'message': 'The club is full.',
          'additionalData': <Object?, Object?>{'limit': 30},
        },
      ],
    );

    final error = (await join('chess')).errorOrNull!;

    expect(error.code, FunctionsErrorCode.failedPrecondition);
    expect(error.message, 'The club is full.');
    expect(error.details, <String, Object?>{'limit': 30});
  });

  test('a platform without the plugin is a failure with unknown', () async {
    final error = (await join('chess')).errorOrNull!;

    expect(error.code, FunctionsErrorCode.unknown);
    expect(error.message, contains('Unable to establish connection'));
  });
}
