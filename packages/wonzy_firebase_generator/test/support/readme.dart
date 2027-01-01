import 'dart:io';

/// The code in `README.md` that contains [text], so that the tests use what
/// users copy.
String readmeCode(String text) =>
    RegExp(r'^```\w*\n([^]*?)^```$', multiLine: true)
        .allMatches(File('README.md').readAsStringSync())
        .map((match) => match[1]!)
        .singleWhere((code) => code.contains(text));

/// The class for which the README shows Security Rules.
final String readmeModel = readmeCode('class User {');

/// The whole file with Security Rules in the README.
final String readmeRules = readmeCode('match /users/{userId}');
