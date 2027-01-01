import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wonzy_firebase_analytics/src/analytics_error.dart';
import 'package:wonzy_firebase_analytics/src/analytics_limits.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// Runs checks and SDK calls, and turns every outcome into a result.
///
/// Without a time limit: the SDK writes an event to the device and answers,
/// and no call waits for the server.
final class AnalyticsGuard {
  /// Reports unexpected errors to a listener, or prints them in a debug build
  /// when there is none. Tests choose [isDebug] and [isWeb].
  const AnalyticsGuard(
    this._onUnexpectedError, {
    bool isDebug = kDebugMode,
    bool isWeb = kIsWeb,
  }) : _isDebug = isDebug,
       _isWeb = isWeb;

  final void Function(AnalyticsError error)? _onUnexpectedError;
  final bool _isDebug;
  final bool _isWeb;

  /// Runs [action]. The future never completes with an error.
  Future<AnalyticsResult<void>> run(Future<void> Function() action) async {
    try {
      await action();
      return const FireSuccess(null);
    } on Object catch (error, stackTrace) {
      final mapped = _toAnalyticsError(error, stackTrace);
      if (mapped.isUnexpected) _report(mapped);
      return FireFailure(mapped);
    }
  }

  /// Tells the developer about something that is not an error, in a debug build
  /// only.
  void warn(String message) {
    if (_isDebug) debugPrint('wonzy_firebase_analytics: $message');
  }

  void _report(AnalyticsError error) {
    final listener = _onUnexpectedError;
    if (listener == null) return warn('$error');
    // A zone, because the listener may be async and fail later.
    runZonedGuarded(() => listener(error), (_, _) {});
  }

  AnalyticsError _toAnalyticsError(Object error, StackTrace stackTrace) {
    final (code, message, cause) = switch (error) {
      AnalyticsProblem(:final code, :final message) => (code, message, null),
      FirebaseException() ||
      PlatformException() ||
      MissingPluginException() when !_hasAnalytics => (
        AnalyticsErrorCode.unsupportedPlatform,
        'There is no Analytics on ${defaultTargetPlatform.name}.',
        error,
      ),
      FirebaseException(:final message) || PlatformException(:final message) =>
        (AnalyticsErrorCode.unknown, message, error),
      _ => (
        AnalyticsErrorCode.unknown,
        'Something that is not from Firebase: a ${error.runtimeType}. It is '
            'left out, because it can hold data of a user.',
        null,
      ),
    };
    return AnalyticsError(
      code,
      message: message,
      cause: cause,
      stackTrace: stackTrace,
    );
  }

  /// Whether the plugin has an implementation, up to firebase_analytics 13.2.0.
  ///
  /// Only asked after a call has failed, so a platform that gets one later
  /// works.
  bool get _hasAnalytics =>
      _isWeb ||
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.macOS => true,
        TargetPlatform.fuchsia ||
        TargetPlatform.linux ||
        TargetPlatform.windows => false,
      };
}
