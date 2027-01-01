// Annotations in places where the generator would not see them. This file is
// never run: the analyzer reads it with the rest, and every warning that is
// expected here is ignored. When an annotation is allowed in such a place, its
// comment is unnecessary, which is reported and fails the gate.
//
// ignore_for_file: document_ignores

import 'package:wonzy_firebase/wonzy_firebase.dart';

// ignore: invalid_annotation_target
@FireCollection('clubs')
void collection() {}

// ignore: invalid_annotation_target
@FireModel()
enum Model { value }

// ignore: invalid_annotation_target
@FireId()
class Ids {
  // ignore: invalid_annotation_target
  @FireId()
  String get id => '';

  // ignore: invalid_annotation_target
  @FireField(name: 'size')
  int length() => 0;

  // ignore: invalid_annotation_target
  @NotEmpty()
  String get name => '';

  // ignore: invalid_annotation_target
  @MaxLength(3)
  void rename() {}

  @Min(1)
  @Max(1.5)
  num? level;
}
