import 'package:flutter/foundation.dart';

/// Lets a test run as if it were in a browser, or not in one.
///
/// Set it back to `null` at the end, like [debugDefaultTargetPlatformOverride].
@visibleForTesting
bool? debugIsWebOverride;

/// Whether the app runs in a browser. [defaultTargetPlatform] does not say so:
/// it is Android in a browser on Android.
bool get isWeb => debugIsWebOverride ?? kIsWeb;
