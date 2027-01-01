import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'message.g.dart';

enum MessageKind { text, image, system }

/// A message in a channel of a team: two parents in the path.
@FireCollection('teams/{teamId}/channels/{channelId}/messages')
class Message {
  const Message(
    this.id,
    this.author,
    this.text, {
    this.kind = MessageKind.text,
    this.attachments = const [],
    this.reactions = const {},
    this.seenBy = const {},
    this.replyTo,
    this.createdAt,
  });

  final String id;
  final MessageAuthor author;
  final String text;
  final MessageKind kind;
  final List<Attachment> attachments;

  /// The ids of the users, under the reaction.
  final Map<String, List<String>> reactions;
  final Map<String, DateTime?> seenBy;
  final String? replyTo;
  final DateTime? createdAt;
}

/// A copy of what the list of messages shows.
@FireModel()
class MessageAuthor {
  const MessageAuthor({required this.id, required this.name});

  final String id;
  final String name;
}

@FireModel()
class Attachment {
  const Attachment({required this.url, this.size, this.thumbnail});

  final String url;
  final int? size;
  final Blob? thumbnail;
}
