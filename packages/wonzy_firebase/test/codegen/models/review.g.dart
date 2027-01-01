// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'review.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
Review _$ReviewFromDoc(FireDoc $doc) {
  final $fields = FireMapReader('Review', $doc.data);
  return Review(
    id: $doc.id,
    title: $fields['title'].asString(),
    author: $fields['author'].asModel(r.ReviewerFireModel.fromFireMap),
    stars: $fields['stars'].orDefault(3, ($value) => $value.asInt()),
    price: $fields['the price'].orNull(($value) => $value.asDouble()),
    tags: $fields['tags'].orDefault(
      const [],
      ($value) => $value.asList(($value) => $value.asString()),
    ),
    topics: $fields['topics'].orNull(
      ($value) => $value.asSet(($value) => $value.asEnum(Topic.values)),
    ),
    readers: $fields['readers'].orDefault(
      const [],
      ($value) => $value.asList(
        ($value) => $value.asModel(r.ReviewerFireModel.fromFireMap),
      ),
    ),
    panels: $fields['panels'].orDefault(
      const {},
      ($value) => $value.asMap(
        ($value) => $value.asList(
          ($value) => $value.orNull(
            ($value) => $value.asModel(PanelFireModel.fromFireMap),
          ),
        ),
      ),
    ),
    note: $fields['note'].orDefault('', ($value) => $value.asString()),
  );
}

Map<String, Object?> _$ReviewToMap(Review $model) => FieldRules.checked(
  'Review',
  const {
    'title': FieldRules(maxLength: 10, isNotEmpty: true),
    'author': FieldRules(fields: r.ReviewerFireModel.fireRules),
    'stars': FieldRules(min: 1, max: 5),
    'the price': FieldRules(max: 9.5),
    'tags': FieldRules(maxLength: 2),
    'topics': FieldRules(isNotEmpty: true),
    'readers': FieldRules(
      maxLength: 3,
      items: FieldRules(fields: r.ReviewerFireModel.fireRules),
    ),
    'panels': FieldRules(
      items: FieldRules(items: FieldRules(fields: PanelFireModel.fireRules)),
    ),
  },
  {
    'title': $model.title,
    'author': r.ReviewerFireModel($model.author).toFireMap(),
    'stars': $model.stars,
    'the price': $model.price,
    'tags': $model.tags,
    'topics': $model.topics?.map(FireValueReader.nameOf).toList(),
    'readers': $model.readers
        .map(($value) => r.ReviewerFireModel($value).toFireMap())
        .toList(),
    'panels': $model.panels.map(
      ($key, $value) => MapEntry(
        $key,
        $value
            .map(
              ($value) => switch ($value) {
                final $value? => PanelFireModel($value).toFireMap(),
                null => null,
              },
            )
            .toList(),
      ),
    ),
    'note': $model.note,
  },
);

/// The fields of [Review].
final class ReviewFields extends TypedFields {
  /// Creates the fields.
  const ReviewFields();

  /// [Review.title]
  FieldRef<String> get title => const FieldRef([
    'title',
  ], rules: FieldRules(maxLength: 10, isNotEmpty: true));

  /// [Review.author]
  r.ReviewerFieldRef<r.Reviewer> get author =>
      const r.ReviewerFieldRef(['author']);

  /// [Review.stars]
  FieldRef<int> get stars =>
      const FieldRef(['stars'], rules: FieldRules(min: 1, max: 5));

  /// [Review.price]
  FieldRef<double?> get price =>
      const FieldRef(['the price'], rules: FieldRules(max: 9.5));

  /// [Review.tags]
  ListFieldRef<String, List<String>> get tags =>
      ListFieldRef(const ['tags'], rules: const FieldRules(maxLength: 2));

  /// [Review.topics]
  ListFieldRef<Topic, Set<Topic>?> get topics => ListFieldRef(
    const ['topics'],
    encodeItem: FireValueReader.nameOf,
    rules: const FieldRules(isNotEmpty: true),
  );

  /// [Review.readers]
  ListFieldRef<r.Reviewer, List<r.Reviewer>> get readers => ListFieldRef(
    const ['readers'],
    encodeItem: ($value) => r.ReviewerFireModel($value).toFireMap(),
    rules: const FieldRules(
      maxLength: 3,
      items: FieldRules(fields: r.ReviewerFireModel.fireRules),
    ),
  );

  /// [Review.panels]
  FieldRef<Map<String, List<Panel?>>> get panels => FieldRef(
    const ['panels'],
    encode: ($value) => $value.map(
      ($key, $value) => MapEntry(
        $key,
        $value
            .map(
              ($value) => switch ($value) {
                final $value? => PanelFireModel($value).toFireMap(),
                null => null,
              },
            )
            .toList(),
      ),
    ),
    rules: const FieldRules(
      items: FieldRules(items: FieldRules(fields: PanelFireModel.fireRules)),
    ),
  );

  /// [Review.note]
  FieldRef<String> get note => const FieldRef(['note']);
}

/// The collection of [Review].
final class ReviewCollection extends TypedCollection<Review, ReviewFields> {
  /// Creates the collection. A [cache] keeps single documents in memory.
  ReviewCollection(super.fire, {super.cache})
    : super(
        path: 'reviews',
        fields: const ReviewFields(),
        fromDoc: _$ReviewFromDoc,
        toMap: _$ReviewToMap,
      );
}

/// The accessor of [ReviewCollection].
extension ReviewWonzyFire on WonzyFire {
  /// The collection of [Review], without a cache in memory.
  ReviewCollection get reviews => ReviewCollection(this);
}

@wonzyCodegenV1
Panel _$PanelFromMap(Map<String, Object?> $map, [FireValueReader? $place]) {
  final $fields = FireMapReader('Panel', $map, $place);
  return Panel(
    chair: $fields['chair'].orNull(
      ($value) => $value.asModel(r.ReviewerFireModel.fromFireMap),
    ),
    room: $fields['room'].orDefault('', ($value) => $value.asString()),
  );
}

Map<String, Object?> _$PanelToMap(Panel $model) => {
  'chair': switch ($model.chair) {
    final $value? => r.ReviewerFireModel($value).toFireMap(),
    null => null,
  },
  'room': $model.room,
};

/// Stores the model inside of a document.
extension PanelFireModel on Panel {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Panel fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$PanelFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$PanelToMap(this);

  /// What a write may contain. The document that contains the model checks it.
  static Map<String, FieldRules> fireRules() => const {
    'chair': FieldRules(fields: r.ReviewerFireModel.fireRules),
  };
}

/// The fields of [Panel] inside of a document.
final class PanelFieldRef<V extends Panel?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const PanelFieldRef(super.segments)
    : super(
        encode: _encode,
        rules: const FieldRules(fields: PanelFireModel.fireRules),
      );

  static Object? _encode(Panel? $value) =>
      $value == null ? null : _$PanelToMap($value);

  /// [Panel.chair]
  r.ReviewerFieldRef<r.Reviewer?> get chair =>
      r.ReviewerFieldRef(pathOf('chair'));

  /// [Panel.room]
  FieldRef<String> get room => FieldRef(pathOf('room'));
}
