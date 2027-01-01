import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/firestore/document_id.dart';

void main() {
  for (final id in ['a', 'a b', 'çğü', '__a', 'a__', '...', '.a', 'a' * 1500]) {
    test('"${id.length > 20 ? '${id.length} bytes' : id}" is valid', () {
      expect(isValidDocumentId(id), isTrue);
    });
  }

  for (final id in [
    '',
    '.',
    '..',
    'a/b',
    '/',
    '__a__',
    'a' * 1501,
    'ç' * 751,
  ]) {
    test('"${id.length > 20 ? '${id.length} characters' : id}" is not', () {
      expect(isValidDocumentId(id), isFalse);
    });
  }
}
