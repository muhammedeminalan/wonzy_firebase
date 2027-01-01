import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:wonzy_firebase_messaging/src/messaging_platform.dart';

/// Whether the app may show notifications, and whether it can still ask.
///
/// After the user has refused, the platforms differ:
///
/// | | State | `requestPermission()` |
/// |---|---|---|
/// | Android 13 and newer, refused once | [denied] | asks once more |
/// | Android 13 and newer, refused twice | [blocked] | does nothing |
/// | Android 13 and newer, dialog swiped away | [blocked] | asks again |
/// | Android 12 and older, turned off | [denied] | does nothing |
/// | iOS and macOS | [blocked] | does nothing |
/// | Web | [blocked] | does nothing |
///
/// A minor version can add values, so end a `switch` with `_`.
enum MessagingPermission {
  /// The user has not been asked yet.
  ///
  /// On Android also when another plugin has asked instead of this package.
  notAsked,

  /// The app may show notifications.
  ///
  /// The user can still have turned off the sound, the banners or, on Android,
  /// a single channel. `nativeMessaging.getNotificationSettings()` tells what
  /// Apple platforms know about that.
  granted,

  /// Notifications arrive quietly, in the notification center only, and the
  /// user has not been asked. Only after `requestPermission(provisional: true)`
  /// on iOS or macOS.
  provisional,

  /// The user has refused, and the system may show its dialog once more.
  /// Android only.
  ///
  /// Android 12 and older have no dialog: when `requestPermission()` returns
  /// this again, only the settings of the system help.
  denied,

  /// The user has refused, and the system does not show its dialog any more.
  /// Explain how to allow notifications in the settings of the system or of the
  /// browser.
  ///
  /// On Android also when the user has swiped the dialog away without an
  /// answer, because the SDK cannot tell that from a second refusal. The system
  /// does ask again then, so let the user try `requestPermission()` once more.
  blocked;

  /// Whether a notification can reach the user: [granted] or [provisional].
  bool get isAllowed => this == granted || this == provisional;
}

/// Translates the state of the SDK, which calls two different things denied.
MessagingPermission messagingPermissionOf(AuthorizationStatus status) =>
    switch (status) {
      AuthorizationStatus.authorized => MessagingPermission.granted,
      AuthorizationStatus.provisional => MessagingPermission.provisional,
      AuthorizationStatus.deniedPermanently => MessagingPermission.blocked,
      AuthorizationStatus.denied =>
        isAndroid ? MessagingPermission.denied : MessagingPermission.blocked,
      // Not by name: the SDK adds values in minor versions.
      _ => MessagingPermission.notAsked,
    };
