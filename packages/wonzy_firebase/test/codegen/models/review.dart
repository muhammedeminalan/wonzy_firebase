import 'package:wonzy_firebase/wonzy_firebase.dart';

import 'reviewer.dart' as r;

part 'review.g.dart';

enum Topic { food, staff }

/// A collection whose fields have limits, and models with limits in them.
@FireCollection('reviews')
class Review {
  const Review({
    required this.id,
    required this.title,
    required this.author,
    this.stars = 3,
    this.price,
    this.tags = const [],
    this.topics,
    this.readers = const [],
    this.panels = const {},
    this.note = '',
  });

  final String id;
  @NotEmpty()
  @MaxLength(10)
  final String title;
  final r.Reviewer author;
  @Min(1)
  @Max(5)
  final int stars;
  @FireField(name: 'the price')
  @Max(9.5)
  final double? price;
  @MaxLength(2)
  final List<String> tags;
  @NotEmpty()
  final Set<Topic>? topics;
  @MaxLength(3)
  final List<r.Reviewer> readers;
  final Map<String, List<Panel?>> panels;
  final String note;
}

/// Has no limit of its own.
@FireModel()
class Panel {
  const Panel({this.chair, this.room = ''});

  final r.Reviewer? chair;
  final String room;
}
