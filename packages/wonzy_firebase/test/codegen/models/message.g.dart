// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'message.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
Message _$MessageFromDoc(FireDoc $doc) {
  final $fields = FireMapReader('Message', $doc.data);
  return Message(
    $doc.id,
    $fields['author'].asModel(MessageAuthorFireModel.fromFireMap),
    $fields['text'].asString(),
    kind: $fields['kind'].orDefault(
      MessageKind.text,
      ($value) => $value.asEnum(MessageKind.values),
    ),
    attachments: $fields['attachments'].orDefault(
      const [],
      ($value) => $value.asList(
        ($value) => $value.asModel(AttachmentFireModel.fromFireMap),
      ),
    ),
    reactions: $fields['reactions'].orDefault(
      const {},
      ($value) => $value.asMap(
        ($value) => $value.asList(($value) => $value.asString()),
      ),
    ),
    seenBy: $fields['seenBy'].orDefault(
      const {},
      ($value) => $value.asMap(
        ($value) => $value.orNull(($value) => $value.asDateTime()),
      ),
    ),
    replyTo: $fields['replyTo'].orNull(($value) => $value.asString()),
    createdAt: $fields['createdAt'].orNull(($value) => $value.asDateTime()),
  );
}

Map<String, Object?> _$MessageToMap(Message $model) => {
  'author': MessageAuthorFireModel($model.author).toFireMap(),
  'text': $model.text,
  'kind': EnumName($model.kind).name,
  'attachments': $model.attachments
      .map(($value) => AttachmentFireModel($value).toFireMap())
      .toList(),
  'reactions': $model.reactions,
  'seenBy': $model.seenBy,
  'replyTo': $model.replyTo,
  'createdAt': $model.createdAt,
};

/// The fields of [Message].
final class MessageFields extends TypedFields {
  /// Creates the fields.
  const MessageFields();

  /// [Message.author]
  MessageAuthorFieldRef<MessageAuthor> get author =>
      const MessageAuthorFieldRef(['author']);

  /// [Message.text]
  FieldRef<String> get text => const FieldRef(['text']);

  /// [Message.kind]
  FieldRef<MessageKind> get kind =>
      FieldRef(const ['kind'], encode: ($value) => EnumName($value).name);

  /// [Message.attachments]
  ListFieldRef<Attachment, List<Attachment>> get attachments => ListFieldRef(
    const ['attachments'],
    encodeItem: ($value) => AttachmentFireModel($value).toFireMap(),
  );

  /// [Message.reactions]
  FieldRef<Map<String, List<String>>> get reactions =>
      const FieldRef(['reactions']);

  /// [Message.seenBy]
  FieldRef<Map<String, DateTime?>> get seenBy => const FieldRef(['seenBy']);

  /// [Message.replyTo]
  FieldRef<String?> get replyTo => const FieldRef(['replyTo']);

  /// [Message.createdAt]
  FieldRef<DateTime?> get createdAt => const FieldRef(['createdAt']);
}

/// The collection of [Message].
final class MessageCollection extends TypedCollection<Message, MessageFields> {
  /// Creates the collection. A [cache] keeps single documents in memory.
  ///
  /// Throws an [ArgumentError] when an id cannot be the id of a document.
  MessageCollection(
    super.fire, {
    required String teamId,
    required String channelId,
    super.cache,
  }) : super(
         path: 'teams/{teamId}/channels/{channelId}/messages',
         ids: {'teamId': teamId, 'channelId': channelId},
         fields: const MessageFields(),
         fromDoc: _$MessageFromDoc,
         toMap: _$MessageToMap,
       );
}

/// The accessor of [MessageCollection].
extension MessageWonzyFire on WonzyFire {
  /// The collection of [Message], without a cache in memory.
  ///
  /// Throws an [ArgumentError] when an id cannot be the id of a document.
  MessageCollection messages({
    required String teamId,
    required String channelId,
  }) => MessageCollection(this, teamId: teamId, channelId: channelId);
}

@wonzyCodegenV1
MessageAuthor _$MessageAuthorFromMap(
  Map<String, Object?> $map, [
  FireValueReader? $place,
]) {
  final $fields = FireMapReader('MessageAuthor', $map, $place);
  return MessageAuthor(
    id: $fields['id'].asString(),
    name: $fields['name'].asString(),
  );
}

Map<String, Object?> _$MessageAuthorToMap(MessageAuthor $model) => {
  'id': $model.id,
  'name': $model.name,
};

/// Stores the model inside of a document.
extension MessageAuthorFireModel on MessageAuthor {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static MessageAuthor fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$MessageAuthorFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$MessageAuthorToMap(this);
}

/// The fields of [MessageAuthor] inside of a document.
final class MessageAuthorFieldRef<V extends MessageAuthor?>
    extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const MessageAuthorFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(MessageAuthor? $value) =>
      $value == null ? null : _$MessageAuthorToMap($value);

  /// [MessageAuthor.id]
  FieldRef<String> get id => FieldRef(pathOf('id'));

  /// [MessageAuthor.name]
  FieldRef<String> get name => FieldRef(pathOf('name'));
}

@wonzyCodegenV1
Attachment _$AttachmentFromMap(
  Map<String, Object?> $map, [
  FireValueReader? $place,
]) {
  final $fields = FireMapReader('Attachment', $map, $place);
  return Attachment(
    url: $fields['url'].asString(),
    size: $fields['size'].orNull(($value) => $value.asInt()),
    thumbnail: $fields['thumbnail'].orNull(($value) => $value.asBlob()),
  );
}

Map<String, Object?> _$AttachmentToMap(Attachment $model) => {
  'url': $model.url,
  'size': $model.size,
  'thumbnail': $model.thumbnail,
};

/// Stores the model inside of a document.
extension AttachmentFireModel on Attachment {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Attachment fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$AttachmentFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$AttachmentToMap(this);
}

/// The fields of [Attachment] inside of a document.
final class AttachmentFieldRef<V extends Attachment?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const AttachmentFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(Attachment? $value) =>
      $value == null ? null : _$AttachmentToMap($value);

  /// [Attachment.url]
  FieldRef<String> get url => FieldRef(pathOf('url'));

  /// [Attachment.size]
  FieldRef<int?> get size => FieldRef(pathOf('size'));

  /// [Attachment.thumbnail]
  FieldRef<Blob?> get thumbnail => FieldRef(pathOf('thumbnail'));
}
