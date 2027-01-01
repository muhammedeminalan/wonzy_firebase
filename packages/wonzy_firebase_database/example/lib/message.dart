import 'package:firebase_database/firebase_database.dart' show ServerValue;
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

/// A message in a chat room.
class Message {
  const Message({required this.author, required this.text})
    : key = null,
      sentAt = null;

  Message.fromNode(DatabaseNode node)
    : key = node.key,
      author = node.fields['author']! as String,
      text = node.fields['text']! as String,
      sentAt = DateTime.fromMillisecondsSinceEpoch(
        node.fields['sentAt']! as int,
      );

  /// `null` for a message that is not written yet, as [sentAt].
  final String? key;
  final String author;
  final String text;

  /// The time of the server.
  final DateTime? sentAt;

  Map<String, Object?> toMap() => {
    'author': author,
    'text': text,
    'sentAt': sentAt?.millisecondsSinceEpoch ?? ServerValue.timestamp,
  };
}

/// Where the data of the app is.
extension Room on WonzyDatabase {
  DatabaseListRef<Message> messagesOf(String roomId) => DatabaseListRef(
    this,
    path: 'rooms/{roomId}/messages',
    keys: {'roomId': roomId},
    fromNode: Message.fromNode,
    toValue: (message) => message.toMap(),
  );

  /// The names of those who are in the room now.
  DatabaseListRef<String> visitorsOf(String roomId) => DatabaseListRef(
    this,
    path: 'rooms/{roomId}/visitors',
    keys: {'roomId': roomId},
    fromNode: (node) => node.value as String,
    toValue: (name) => name,
  );
}
