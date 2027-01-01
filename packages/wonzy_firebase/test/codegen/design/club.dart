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
