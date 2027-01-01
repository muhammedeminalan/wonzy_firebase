import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:wonzy_firebase_database/src/database_error.dart';

/// Turns anything that a call threw into a [DatabaseError] about [path].
DatabaseError toDatabaseError(
  Object error,
  StackTrace stackTrace, {
  String? path,
}) {
  DatabaseError as(DatabaseErrorCode code, String? message, {Object? reason}) =>
      DatabaseError(
        code,
        message: message,
        path: path,
        reason: reason,
        cause: error,
        stackTrace: stackTrace,
      );
  return switch (error) {
    DatabaseError() => error,
    DatabaseAbort(:final reason) => as(
      DatabaseErrorCode.abortedByCaller,
      null,
      reason: reason,
    ),
    TimeoutException() => as(
      DatabaseErrorCode.timeout,
      'The server has not answered in time.',
    ),
    FirebaseException(:final code, :final message) ||
    PlatformException(
      :final code,
      :final message,
    ) => as(databaseErrorCodeOf(code, message), message),
    _ => as(DatabaseErrorCode.unknown, describe(error)),
  };
}

/// Describes [error] without the value that caused it, which can be data of a
/// user. The whole text stays in `DatabaseError.cause`.
String describe(Object error) => switch (error) {
  FormatException(:final message) => 'FormatException: $message',
  ArgumentError(:final name?, :final message) =>
    'ArgumentError: $name: $message',
  ArgumentError(:final message) => 'ArgumentError: $message',
  _ => '$error',
};

/// Translates `FirebaseException.code`.
///
/// The names are the same on every platform, but not every platform sends one:
/// [message] is what tells `unknown` errors apart.
DatabaseErrorCode databaseErrorCodeOf(String code, [String? message]) =>
    switch (code) {
      'permission-denied' => DatabaseErrorCode.permissionDenied,
      'expired-token' || 'invalid-token' => DatabaseErrorCode.unauthenticated,
      'unavailable' || 'network-error' => DatabaseErrorCode.unavailable,
      'disconnected' => DatabaseErrorCode.disconnected,
      'data-stale' ||
      'max-retries' ||
      'overridden-by-set' ||
      // Windows: another transaction runs at the same place.
      'conflicting-operation-in-progress' => DatabaseErrorCode.aborted,
      // The second one is for a transaction on Android when the app closes.
      'write-cancelled' || 'cancelled' => DatabaseErrorCode.cancelled,
      'index-not-defined' => DatabaseErrorCode.indexNotDefined,
      // Android gave up waiting for the body of a transaction.
      'deadline-exceeded' => DatabaseErrorCode.timeout,
      // Windows: a value that the database cannot store.
      'invalid-variant-type' => DatabaseErrorCode.invalidArgument,
      // 'failure', 'user-code-exception', 'transaction-aborted-by-user', which
      // the plugin does not let through, 'unknown' and whatever comes later.
      _ => _codeOfMessage(message ?? ''),
    };

/// Android sends no code for a failed single read, and Apple platforms none for
/// what the SDK itself does to a transaction. The text of the SDK is left.
DatabaseErrorCode _codeOfMessage(String message) {
  final text = message.toLowerCase();
  // The whole message on Apple platforms, see FConstants.m and FRepo.m of
  // firebase-ios-sdk 13.3.0.
  switch (text) {
    case 'maxretry' || 'set' || 'datastale':
      return DatabaseErrorCode.aborted;
    case 'disconnect' || 'client was disconnected while running a transaction':
      return DatabaseErrorCode.disconnected;
  }
  if (text.contains('index not defined')) {
    return DatabaseErrorCode.indexNotDefined;
  }
  if (text.contains('permission denied') ||
      text.contains('permission_denied') ||
      text.contains("doesn't have permission")) {
    return DatabaseErrorCode.permissionDenied;
  }
  if (text.contains('client is offline') || text.contains('client offline')) {
    return DatabaseErrorCode.unavailable;
  }
  return DatabaseErrorCode.unknown;
}
