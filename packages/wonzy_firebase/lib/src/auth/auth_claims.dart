import 'package:meta/meta.dart';

/// What the id token of a user says: the claims of Firebase and the custom ones
/// that your server has set, such as a role.
///
/// Good for choosing what the app shows. The decision itself belongs in
/// Security Rules or on your server.
@immutable
final class AuthClaims {
  /// Copies [claims], for example to return them from a fake in a test.
  AuthClaims(Map<String, Object?> claims) : all = _copyOf(claims);

  /// Every claim, for what [value] cannot tell.
  final Map<String, Object?> all;

  /// Whether the claim [name] is exactly `true`, for example
  /// `claims.isTrue('admin')`.
  bool isTrue(String name) => all[name] == true;

  /// The claim [name], or `null` when it is missing or is not a [T].
  ///
  /// Ask for a [num] when it is a number, because the web has no [int] of its
  /// own, for a `List<Object?>` when it is a list, and for a
  /// `Map<String, Object?>` when it has claims of its own.
  T? value<T extends Object>(String name) => switch (all[name]) {
    final T value => value,
    _ => null,
  };

  /// The SDK gives a nested map as a `Map<Object?, Object?>`, although a token
  /// is JSON and has no other keys than texts.
  static Map<String, Object?> _copyOf(Map<Object?, Object?> claims) =>
      Map.unmodifiable({
        for (final MapEntry(:key, :value) in claims.entries)
          '$key': _valueOf(value),
      });

  static Object? _valueOf(Object? value) => switch (value) {
    final Map<Object?, Object?> map => _copyOf(map),
    final List<Object?> list => List<Object?>.unmodifiable(list.map(_valueOf)),
    _ => value,
  };

  /// Only the names: a log must not collect personal data.
  @override
  String toString() => 'AuthClaims(${all.keys.join(', ')})';
}
