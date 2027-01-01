import 'package:flutter/foundation.dart';

/// Lets a test run as if it were in a browser, or not in one.
///
/// Set it back to `null` at the end, like [debugDefaultTargetPlatformOverride].
@visibleForTesting
bool? debugIsWebOverride;

/// Whether the app runs in a browser. [defaultTargetPlatform] does not say so:
/// it is Android in a browser on Android.
bool get isWeb => debugIsWebOverride ?? kIsWeb;

/// Whether the app runs natively where `firebase_messaging` has native code.
///
/// Somewhere else the SDK says that notifications are allowed.
bool get isMobileOrMac =>
    !isWeb &&
    switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      TargetPlatform.fuchsia ||
      TargetPlatform.linux ||
      TargetPlatform.windows => false,
    };

/// Whether the app runs natively on Android.
bool get isAndroid => !isWeb && defaultTargetPlatform == TargetPlatform.android;
