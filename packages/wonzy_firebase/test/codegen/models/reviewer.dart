import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'reviewer.g.dart';

/// A nested model of another library with limits.
@FireModel()
class Reviewer {
  const Reviewer({required this.name, this.age, this.friend});

  @NotEmpty()
  @MaxLength(5)
  final String name;
  @Min(18)
  final int? age;
  final Reviewer? friend;
}
