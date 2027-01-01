import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';
import 'package:wonzy_firebase_example/club.dart';
import 'package:wonzy_firebase_example/firebase.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final reads = ValueNotifier(0);
  final fire = WonzyFire(
    await connectToEmulator(),
    config: FireConfig(
      observer: (call) {
        reads.value += call.reads;
        debugPrint('$call');
      },
    ),
  );
  runApp(
    MaterialApp(
      home: ClubsPage(fire: fire, reads: reads),
    ),
  );
}

/// Loads clubs page by page. A club can be added, renamed, and deleted with a
/// way back.
class ClubsPage extends StatefulWidget {
  const ClubsPage({required this.fire, required this.reads, super.key});

  final WonzyFire fire;

  /// What the app has cost since it was opened.
  final ValueListenable<int> reads;

  @override
  State<ClubsPage> createState() => _ClubsPageState();
}

class _ClubsPageState extends State<ClubsPage> {
  final _clubs = <Club>[];
  PageCursor? _next;
  FirestoreError? _error;
  var _isLoading = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPage());
  }

  /// Loads the first page, or the one after [after].
  Future<void> _loadPage({PageCursor? after}) async {
    setState(() => _isLoading = true);
    final result = await widget.fire.clubs
        .orderBy((c) => c['name'].ascending())
        .getPage(limit: 10, after: after);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      switch (result) {
        case FireSuccess(:final data):
          if (after == null) _clubs.clear();
          _clubs.addAll(data.items);
          _next = data.next;
          _error = null;
        case FireFailure(:final error):
          _error = error;
      }
    });
  }

  /// Says how a write ended, then loads the list again.
  Future<void> _write(
    Future<FirestoreResult<WriteReceipt>> write,
    String done, {
    SnackBarAction? action,
  }) async {
    final text = switch (await write) {
      FireSuccess(data: WriteReceipt(status: WriteStatus.confirmed)) => done,
      FireSuccess() => '$done It is sent when the device is online.',
      FireFailure(:final error) => 'That did not work: ${error.code.name}',
    };
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text), action: action));
    await _loadPage();
  }

  Future<void> _add() => _write(
    widget.fire.clubs.add(Club(name: 'Club ${_clubs.length + 1}')),
    'Added.',
  );

  Future<void> _addMember(Club club) => _write(
    widget.fire.clubs.update(club.id, (c) => [c['members'].increment(1)]),
    '${club.name} has a new member.',
  );

  Future<void> _delete(Club club) => _write(
    widget.fire.clubs.softDelete(club.id, actorId: 'demo-user'),
    '${club.name} is deleted.',
    action: SnackBarAction(
      label: 'Undo',
      onPressed: () =>
          _write(widget.fire.clubs.restore(club.id), '${club.name} is back.'),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Clubs'),
      actions: [
        ValueListenableBuilder(
          valueListenable: widget.reads,
          builder: (_, reads, _) => Text('$reads reads'),
        ),
        const SizedBox(width: 16),
      ],
    ),
    floatingActionButton: FloatingActionButton(
      onPressed: _add,
      tooltip: 'Add a club',
      child: const Icon(Icons.add),
    ),
    body: RefreshIndicator(
      onRefresh: _loadPage,
      child: ListView(
        children: [
          if (_error case final error?)
            ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(error.code.name),
              subtitle: Text(error.message ?? ''),
              trailing: TextButton(
                onPressed: _loadPage,
                child: const Text('Try again'),
              ),
            ),
          for (final club in _clubs)
            ListTile(
              title: Text(club.name),
              subtitle: Text('${club.members} members'),
              onTap: () => _addMember(club),
              trailing: IconButton(
                onPressed: () => _delete(club),
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
              ),
            ),
          if (_isLoading)
            const Center(child: CircularProgressIndicator())
          else if (_next case final next?)
            TextButton(
              onPressed: () => _loadPage(after: next),
              child: const Text('Load more'),
            ),
        ],
      ),
    ),
  );
}
