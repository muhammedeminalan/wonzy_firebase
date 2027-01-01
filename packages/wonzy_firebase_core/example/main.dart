// An example prints what it does.
// ignore_for_file: avoid_print

import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// The errors of one product, with a code to switch on.
enum ClubErrorCode { offline }

final class ClubError implements FireError {
  const ClubError(this.code, {this.message, this.cause, this.stackTrace});

  final ClubErrorCode code;

  @override
  final String? message;

  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;

  @override
  bool get isUnexpected => false;
}

FireResult<int, ClubError> countClubs({required bool isOnline}) => isOnline
    ? const FireSuccess(3)
    : const FireFailure(
        ClubError(ClubErrorCode.offline, message: 'There is no network.'),
      );

void main() {
  for (final isOnline in [true, false]) {
    final result = countClubs(isOnline: isOnline);
    switch (result) {
      case FireSuccess(:final data):
        print('There are $data clubs.');
      case FireFailure(:final error):
        print('That did not work (${error.code.name}): ${error.message}');
    }
  }
}
