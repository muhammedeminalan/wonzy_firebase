# Example

A collection of clubs, in `lib/club.dart`:

```dart
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'club.g.dart';

@FireCollection('clubs', softDelete: true)
class Club {
  const Club({required this.id, required this.name, required this.memberCount});

  @FireId()
  final String id;
  final String name;
  final int memberCount;
}
```

`dart run build_runner build` writes `lib/club.g.dart`. Then `fire.clubs` is a typed
collection:

```dart
final page = await fire.clubs
    .where((c) => c.name.isEqualTo('Chess'))
    .orderBy((c) => c.memberCount.descending())
    .getPage(limit: 20);

final updated = await fire.clubs.update(
  id,
  (c) => [c.memberCount.increment(1)],
);
if (updated.isSuccess) print('One more member.');

final deleted = await fire.clubs.softDelete(id, actorId: uid);
if (deleted.isSuccess) print('Deleted. restore() brings it back.');
```

The repository has [more models][models] with the code that is generated for them: an order of
a shop, the profile of a user and the messages of a channel.

[models]: https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase/test/codegen/models
