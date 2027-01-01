import 'package:meta/meta.dart';

/// Something that happens in the app, such as joining a club.
///
/// Declare each event once. A constant is enough when it has no parameters:
///
/// ```dart
/// const searchOpened = AnalyticsEvent('search_opened');
/// ```
///
/// With parameters, write a class whose constructor names and types them. Then
/// nobody can misspell one or forget it:
///
/// ```dart
/// final class ClubJoined extends AnalyticsEvent {
///   ClubJoined({required String kind, required int members})
///     : super('club_joined', {'kind': kind, 'members': members});
/// }
/// ```
///
/// Extend this class and do not implement it: a minor version can add members.
///
/// Nothing is checked here. `WonzyAnalytics.log` does it, because a wrong event
/// must not break the app.
@immutable
class AnalyticsEvent {
  /// Describes an event with its [name] and [parameters].
  ///
  /// The limits of Firebase:
  ///
  /// - A name has 1 to 40 letters, digits and underscores, and starts with a
  ///   letter. Letters of every language work, such as `kulüp_açıldı`, but
  ///   Android drops a name with a combining mark, as in Hindi and Thai.
  ///   `Share` and `share` are two events. The same is true for the name of a
  ///   parameter.
  /// - `firebase_`, `google_` and `ga_` are reserved at the start of a name.
  ///   Some whole names are too, such as `error` and `session_start`.
  /// - A value is a [String] or a [num]. Use 1 and 0 for a [bool]. A parameter
  ///   that is `null` is left out.
  /// - There are at most 25 parameters, and a text has at most 100 characters.
  ///   With Analytics 360 it is 100 and 500. Nothing tells the app which plan
  ///   it has, so an event between the two is sent. Without 360, Analytics
  ///   then leaves out what is too much.
  /// - A `value` needs a `currency` of three letters, such as `EUR`, in a
  ///   `purchase` and in everything that you mark as a key event. Otherwise
  ///   Analytics leaves the value out, and the revenue is missing.
  /// - The app of one user can send 500 different names, or 2,000 with
  ///   Analytics 360. Nobody checks that here. The web has no such limit.
  ///
  /// A debug build prints a warning when a text or the number of parameters is
  /// over the limit without 360, and when a `purchase` has no currency.
  ///
  /// Parameters are sent as they are. Google forbids data that identifies a
  /// person, such as a name or an email address.
  const AnalyticsEvent(this.name, [this.parameters = const {}]);

  /// What happened, such as `club_joined`.
  final String name;

  /// What is worth knowing about it, such as `{'members': 12}`.
  final Map<String, Object?> parameters;

  /// Without the parameters, which can be data of a user.
  @override
  String toString() => 'AnalyticsEvent($name)';
}
