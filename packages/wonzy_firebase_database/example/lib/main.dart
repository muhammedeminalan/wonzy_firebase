import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';
import 'package:wonzy_firebase_database_example/firebase.dart';
import 'package:wonzy_firebase_database_example/message.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = WonzyDatabase(await connectToEmulator());
  runApp(MaterialApp(home: RoomPage(db: db)));
}

/// A chat room. The messages come in pages, the newest first. Those that are
/// written later come from a stream.
class RoomPage extends StatefulWidget {
  const RoomPage({required this.db, super.key});

  final WonzyDatabase db;

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  static const _name = 'Ada';

  late final DatabaseListRef<Message> _messages = widget.db.messagesOf('lobby');
  late final DatabaseListRef<String> _visitors = widget.db.visitorsOf('lobby');

  /// This device, for as long as the page is open.
  late final DatabaseValueRef<String> _me = _visitors.child(_visitors.newKey());

  /// By the time of the server and not by key. A key has the time of a device:
  /// a message that waited in a queue would be stored between those that are
  /// loaded already, where neither a page nor the stream shows it.
  late final DatabaseQuery<Message> _byTime = _messages.orderByChild('sentAt');

  // A stream must be the same for every build.
  late final Stream<DatabaseResult<List<String>>> _names = _visitors
      .watchList();
  Stream<DatabaseResult<List<Message>>>? _newer;

  late final StreamSubscription<bool> _connection;
  final _text = TextEditingController();
  final _loaded = <Message>[];
  PageCursor? _next;

  @override
  void initState() {
    super.initState();
    // The server removes the visitor once. So the order is given again for
    // every connection, and before the visitor is there.
    _connection = widget.db.watchConnection().listen((isConnected) async {
      if (!isConnected) return;
      final order = await _me.removeOnDisconnect();
      if (order.isSuccess) unawaited(_me.set(_name));
    });
    unawaited(_loadPage());
  }

  @override
  void dispose() {
    unawaited(_connection.cancel());
    unawaited(_me.remove());
    _text.dispose();
    super.dispose();
  }

  /// Loads the messages before the ones that are shown.
  Future<void> _loadPage() async {
    final result = await _byTime.getPage(after: _next, isDescending: true);
    if (!mounted) return;
    switch (result) {
      case FireSuccess(:final data):
        setState(() {
          // With the newest one, because others can have the same time.
          _newer ??= _messages
              .orderByChild(
                'sentAt',
                startAt: data.items.firstOrNull?.sentAt?.millisecondsSinceEpoch,
              )
              .watchList();
          _loaded.addAll(data.items);
          _next = data.next;
        });
      case FireFailure(:final error):
        _say('Loading failed: ${error.code.name}');
    }
  }

  Future<void> _send() async {
    final message = Message(author: _name, text: _text.text);
    _text.clear();
    final result = await _messages.push(message);
    if (!mounted) return;
    switch (result) {
      case FireSuccess(data: PushReceipt(isConfirmed: true)):
        break;
      case FireSuccess(:final data):
        _say('Sent when you are online again.');
        final settled = await data.settled;
        if (mounted && !settled.isSuccess) _say('The message was rejected.');
      case FireFailure(:final error):
        _say('Not sent: ${error.code.name}');
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: StreamBuilder(
        stream: _names,
        builder: (context, snapshot) =>
            Text('Here: ${snapshot.data?.dataOrNull?.join(', ') ?? '-'}'),
      ),
    ),
    body: Column(
      children: [
        Expanded(
          child: StreamBuilder(
            stream: _newer,
            builder: (context, snapshot) {
              final loaded = {for (final message in _loaded) message.key};
              final newer = [
                for (final message in snapshot.data?.dataOrNull ?? <Message>[])
                  if (!loaded.contains(message.key)) message,
              ];
              return ListView(
                reverse: true,
                children: [
                  for (final message in newer.reversed.followedBy(_loaded))
                    ListTile(
                      title: Text(message.text),
                      subtitle: Text('${message.author}, ${message.sentAt}'),
                    ),
                  if (_next != null || _newer == null)
                    TextButton(
                      onPressed: _loadPage,
                      child: const Text('Load older messages'),
                    ),
                ],
              );
            },
          ),
        ),
        TextField(
          controller: _text,
          decoration: const InputDecoration(hintText: 'Message'),
          onSubmitted: (_) => _send(),
        ),
      ],
    ),
  );
}
