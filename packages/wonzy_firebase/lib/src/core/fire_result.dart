import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/core/fire_error.dart';

/// The outcome of a call that can fail: a [FireSuccess] or a [FireFailure].
///
/// Calls return their failures instead of throwing them, so a `switch` has to
/// handle both cases:
///
/// ```dart
/// switch (await clubs.get(id)) {
///   case FireSuccess(:final data):
///     show(data);
///   case FireFailure(:final error):
///     showError(error.code);
/// }
/// ```
@immutable
sealed class FireResult<T, E extends FireError> {
  const FireResult();

  /// Whether this is a [FireSuccess].
  bool get isSuccess => this is FireSuccess<T, E>;

  /// The data of a success, `null` for a failure.
  ///
  /// When [T] is nullable, a success can hold `null` as well. Use [isSuccess]
  /// or a `switch` to tell them apart.
  T? get dataOrNull => switch (this) {
    FireSuccess(:final data) => data,
    FireFailure() => null,
  };

  /// The error of a failure, `null` for a success.
  E? get errorOrNull => switch (this) {
    FireSuccess() => null,
    FireFailure(:final error) => error,
  };

  /// Turns both cases into one value. Whatever the callbacks throw is not
  /// caught.
  R fold<R>({
    required R Function(T data) onSuccess,
    required R Function(E error) onFailure,
  }) => switch (this) {
    FireSuccess(:final data) => onSuccess(data),
    FireFailure(:final error) => onFailure(error),
  };

  /// Converts the data of a success. A failure keeps its error, and [convert]
  /// is not called. Whatever [convert] throws is not caught.
  FireResult<R, E> map<R>(R Function(T data) convert) => switch (this) {
    FireSuccess(:final data) => FireSuccess(convert(data)),
    FireFailure(:final error) => FireFailure(error),
  };
}

/// Chaining calls that can fail.
///
/// An extension, because a method would throw a [TypeError] when the result is
/// held with a wider error type, such as `FireResult<int, FireError>`.
extension FireResultChaining<T, E extends FireError> on FireResult<T, E> {
  /// Continues a success with [next], which can fail itself. A failure keeps
  /// its error, and [next] is not called.
  ///
  /// Whatever [next] throws is not caught.
  FireResult<R, E> flatMap<R>(FireResult<R, E> Function(T data) next) =>
      switch (this) {
        FireSuccess(:final data) => next(data),
        FireFailure(:final error) => FireFailure(error),
      };
}

/// A call that worked.
final class FireSuccess<T, E extends FireError> extends FireResult<T, E> {
  /// Creates a success that holds [data].
  const FireSuccess(this.data);

  /// What the call returned.
  final T data;

  @override
  bool operator ==(Object other) =>
      other is FireSuccess<T, E> &&
      other.runtimeType == runtimeType &&
      other.data == data;

  @override
  int get hashCode => Object.hash(FireSuccess, data);

  @override
  String toString() => 'FireSuccess($data)';
}

/// A call that failed for an expected reason.
final class FireFailure<T, E extends FireError> extends FireResult<T, E> {
  /// Creates a failure with its [error].
  const FireFailure(this.error);

  /// Why the call failed.
  final E error;

  @override
  bool operator ==(Object other) =>
      other is FireFailure<T, E> &&
      other.runtimeType == runtimeType &&
      other.error == error;

  @override
  int get hashCode => Object.hash(FireFailure, error);

  @override
  String toString() => 'FireFailure($error)';
}
