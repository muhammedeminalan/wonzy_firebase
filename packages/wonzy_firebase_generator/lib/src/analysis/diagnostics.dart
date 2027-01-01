import 'package:analyzer/dart/element/element.dart';
import 'package:source_gen/source_gen.dart';

/// A build error at [element].
///
/// [problem] says what is wrong, and [fix] what to write instead. Both are in
/// the message, because source_gen does not print
/// [InvalidGenerationSource.todo].
InvalidGenerationSource invalid(
  Element element,
  String problem, {
  required String fix,
}) => InvalidGenerationSource('$problem\n$fix', todo: fix, element: element);

/// Ends most fixes: every field can be left out of the document.
const ignoreHint = 'exclude the field with @FireField(ignore: true)';
