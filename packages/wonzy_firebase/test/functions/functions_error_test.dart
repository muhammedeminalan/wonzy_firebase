import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/functions.dart';

void main() {
  group('isUnexpected', () {
    const unexpected = {
      FunctionsErrorCode.invalidArgument,
      FunctionsErrorCode.unimplemented,
      FunctionsErrorCode.internal,
      FunctionsErrorCode.dataLoss,
      FunctionsErrorCode.unknown,
      FunctionsErrorCode.parse,
    };

    for (final code in FunctionsErrorCode.values) {
      test('is ${unexpected.contains(code)} for ${code.name}', () {
        expect(FunctionsError(code).isUnexpected, unexpected.contains(code));
      });
    }
  });

  test('toString shows what is known, but no data of the user', () {
    const short = FunctionsError(FunctionsErrorCode.unavailable);
    const long = FunctionsError(
      FunctionsErrorCode.notFound,
      function: 'joinClub',
      message: 'odd',
      details: {'email': 'ada@example.com'},
    );

    expect('$short', 'FunctionsError(unavailable)');
    expect(
      '$long',
      'FunctionsError(notFound, function: joinClub, message: odd)',
    );
  });
}
