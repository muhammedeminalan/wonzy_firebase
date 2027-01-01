import 'package:meta/meta.dart';

/// What the id token of a user says: the claims of Firebase and the custom ones
/// that your server has set, such as a role.
///
/// Good for choosing what the app shows. The decision itself belongs in
/// Security Rules or on your server.
@immutable
final class AuthClaims {
  /// Copies [claims], for example to return them from a fake in a test.
  AuthClaims(Map<String, Object?> claims) : all = Map.unmodifiable(claims);

  /// Every claim, for what [value] cannot tell.
  final Map<String, Object?> all;

  /// Whether the claim [name] is exactly `true`, for example
  /// `claims.isTrue('admin')`.
  bool isTrue(String name) => all[name] == true;

  /// The claim [name], or `null` when it is missing or is not a [T].
  ///
  /// Ask for a [num] when it is a number, because the web has no [int] of its
  /// own, and for a `List<Object?>` when it is a list.
  T? value<T extends Object>(String name) => switch (all[name]) {
    final T value => value,
    _ => null,
  };

  /// Only the names: a log must not collect personal data.
  @override
  String toString() => 'AuthClaims(${all.keys.join(', ')})';
}
