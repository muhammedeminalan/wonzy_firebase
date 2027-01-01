import 'package:flutter/foundation.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';

/// The model of the tests.
@immutable
final class Message {
  const Message(this.text, {this.rank});

  Message.fromNode(DatabaseNode node)
    : this(node.fields['text']! as String, rank: node.fields['rank']);

  final String text;
  final Object? rank;

  Map<String, Object?> toMap() => {'text': text, 'rank': ?rank};

  @override
  bool operator ==(Object other) =>
      other is Message && other.text == text && other.rank == rank;

  @override
  int get hashCode => Object.hash(text, rank);

  @override
  String toString() => 'Message($text, $rank)';
}

/// The list of the tests.
DatabaseListRef<Message> messagesOf(WonzyDatabase db) => DatabaseListRef(
  db,
  path: 'rooms/{roomId}/messages',
  keys: const {'roomId': 'a'},
  fromNode: Message.fromNode,
  toValue: (message) => message.toMap(),
);

/// A number below a path of two keys.
DatabaseValueRef<int> counterOf(WonzyDatabase db) => DatabaseValueRef(
  db,
  path: 'rooms/a/count',
  fromNode: (node) => node.value as int,
  toValue: (count) => count,
);

/// What is stored when [messages] are, by key.
Map<String, Object?> treeOf(Map<String, Object?> messages) => {
  'rooms': {
    'a': {'messages': messages},
  },
};
