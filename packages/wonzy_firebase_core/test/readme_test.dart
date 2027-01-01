// The code prints, as examples do.
// ignore_for_file: avoid_print

import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

import '../example/main.dart' as example;
import '../example/main.dart' show ClubError, countClubs;

final class ClubCursor extends PageCursor {
  const ClubCursor(this.lastName);

  final String lastName;
}

void main() {
  test('the example runs', () {
    final printed = <String>[];
    runZoned(
      example.main,
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => printed.add(line),
      ),
    );
    expect(printed, [
      'There are 3 clubs.',
      'That did not work (offline): There is no network.',
    ]);
  });

  test('a result can be read in several ways', () {
    FireResult<double, ClubError> divideByTowns(int clubs) =>
        FireSuccess(clubs / 2);

    (Object?, Object?) read(FireResult<int, ClubError> result) {
      if (!result.isSuccess) print('That did not work.');
      final count = result.dataOrNull ?? 0;
      final code = result.errorOrNull?.code;

      final text = result.fold(
        onSuccess: (clubs) => '$clubs clubs',
        onFailure: (error) => 'No clubs: ${error.code.name}',
      );
      final isLarge = result.map((clubs) => clubs > 100);
      final perTown = result.flatMap(divideByTowns);
      return (
        (count, code?.name, text),
        (isLarge.dataOrNull, perTown.dataOrNull),
      );
    }

    expect(read(countClubs(isOnline: true)), (
      (3, null, '3 clubs'),
      (false, 1.5),
    ));
    expect(
      () => expect(read(countClubs(isOnline: false)), (
        (0, 'offline', 'No clubs: offline'),
        (null, null),
      )),
      prints('That did not work.\n'),
    );
  });

  test('a page can have a cursor of its own', () {
    const page = PageResult(items: ['Chess'], next: ClubCursor('Chess'));
    expect(page.hasMore, isTrue);
    expect((page.next! as ClubCursor).lastName, 'Chess');
    expect(const PageResult(items: ['Chess']).hasMore, isFalse);
  });

  test('every block of the README is in this file or in the example', () {
    String withoutSpaces(String text) => text
        .replaceAll(RegExp(r'\s'), '')
        .replaceAllMapped(RegExp(r',([)\]}])'), (match) => match[1]!);
    final sources = [
      for (final path in ['test/readme_test.dart', 'example/main.dart'])
        withoutSpaces(File(path).readAsStringSync()),
    ];
    final blocks = RegExp(
      r'```dart\n(.*?)```',
      dotAll: true,
    ).allMatches(File('README.md').readAsStringSync());
    for (final block in blocks.map((match) => match[1]!)) {
      // The package of the example is the one that an app installs.
      if (block.startsWith("import 'package:wonzy_firebase/")) continue;
      expect(
        sources.any((source) => source.contains(withoutSpaces(block))),
        isTrue,
        reason: block,
      );
    }
  });
}
