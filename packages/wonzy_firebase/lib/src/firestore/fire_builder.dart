import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase/src/firestore/wonzy_fire.dart';

/// Builds a widget from the documents of a query, now and after every change.
///
/// ```dart
/// FireBuilder(
///   query: fire.clubs.orderBy((c) => c.name.ascending()),
///   builder: (context, clubs) => switch (clubs) {
///     null => const CircularProgressIndicator(),
///     FireSuccess(:final data) => Text('${data.length} clubs'),
///     FireFailure(:final error) => Text(error.code.name),
///   },
/// )
/// ```
///
/// The [query] can be written in the `build` method: as long as it is equal to
/// the one before, the widget keeps listening and nothing is read again. With
/// another one it starts anew.
///
/// Costs what [FireQuery.watchList] costs. To try again after a failure, give
/// the widget another [key].
final class FireBuilder<T extends Object> extends StatefulWidget {
  /// Creates the widget.
  const FireBuilder({required this.query, required this.builder, super.key});

  /// Which documents to listen to.
  final FireQuery<T, TypedFields> query;

  /// Builds the widget. The result is `null` until there is an answer for
  /// [query].
  final Widget Function(BuildContext context, FirestoreResult<List<T>>? result)
  builder;

  @override
  State<FireBuilder<T>> createState() => _FireBuilderState<T>();
}

final class _FireBuilderState<T extends Object> extends State<FireBuilder<T>> {
  late StreamSubscription<void> _subscription;
  FirestoreResult<List<T>>? _result;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(FireBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query == oldWidget.query) return;
    unawaited(_subscription.cancel());
    _result = null;
    _listen();
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }

  void _listen() => _subscription = widget.query.watchList().listen(
    (result) => setState(() => _result = result),
  );

  @override
  Widget build(BuildContext context) => widget.builder(context, _result);
}
