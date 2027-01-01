import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase_analytics/src/analytics_error.dart';
import 'package:wonzy_firebase_analytics/src/analytics_event.dart';
import 'package:wonzy_firebase_analytics/src/analytics_guard.dart';
import 'package:wonzy_firebase_analytics/src/analytics_limits.dart';

/// Firebase Analytics that says when something is wrong, and never gets in the
/// way of the app.
///
/// ```dart
/// final analytics = WonzyAnalytics(FirebaseAnalytics.instance);
///
/// analytics.log(ClubJoined(kind: 'chess', members: 12));
/// ```
///
/// No method throws, and no future completes with an error. What you log is for
/// you and not for the user, so there is nothing to show when it fails, and
/// nothing to wait for: the methods that log can be called without `await`.
/// Problems are bugs of the app. They go to `onUnexpectedError`.
///
/// A failure means that nothing was sent. Analytics itself would send an event
/// without the wrong parameter, and your reports would have a hole that nobody
/// knows about. Only what every platform and every plan of Analytics refuses is
/// a failure.
///
/// A success means that the SDK has taken the event. The device keeps it and
/// sends it later, also after having been offline. Whether it arrives, and
/// whether collection is switched on, nobody says. [AnalyticsEvent.new] has the
/// cases where Analytics leaves something out of it.
final class WonzyAnalytics {
  /// Wraps [nativeAnalytics]. Create one and share it.
  ///
  /// [onUnexpectedError] is called for every error with
  /// [AnalyticsError.isUnexpected], for example to send it to a crash reporting
  /// service. Whatever it throws is ignored. Without it, a debug build prints
  /// these errors, and other builds say nothing.
  WonzyAnalytics(
    this.nativeAnalytics, {
    void Function(AnalyticsError error)? onUnexpectedError,
  }) : _guard = AnalyticsGuard(onUnexpectedError);

  /// The instance of the SDK, for what this package does not cover, such as the
  /// items of a shop or `resetAnalyticsData`.
  ///
  /// Its calls are not checked, and they can throw.
  final FirebaseAnalytics nativeAnalytics;

  final AnalyticsGuard _guard;

  /// Logs [event].
  ///
  /// Fails with [AnalyticsErrorCode.invalidName],
  /// [AnalyticsErrorCode.reservedName], [AnalyticsErrorCode.tooManyParameters]
  /// or [AnalyticsErrorCode.invalidValue] when it breaks one of the limits that
  /// [AnalyticsEvent.new] lists.
  @awaitNotRequired
  Future<AnalyticsResult<void>> log(AnalyticsEvent event) => _guard.run(() {
    final parameters = checkEvent(event, warn: _guard.warn);
    return nativeAnalytics.logEvent(name: event.name, parameters: parameters);
  });

  /// Logs that the user sees the screen with this [name].
  ///
  /// For routes of a navigator, use the `FirebaseAnalyticsObserver` of
  /// firebase_analytics. This is for what has no route, such as a tab.
  ///
  /// The reports of Analytics often show [screenClass]. Without it they have
  /// the name of the native view, which is the same for every screen of a
  /// Flutter app.
  ///
  /// Android ignores it while the app is in the background.
  ///
  /// Fails with [AnalyticsErrorCode.invalidValue] when one of the two is empty
  /// or too long. The limits are the ones of a text in an event.
  @awaitNotRequired
  Future<AnalyticsResult<void>> logScreenView(
    String name, {
    String? screenClass,
  }) => _guard.run(() {
    checkEvent(
      AnalyticsEvent('screen_view', {
        'screen_name': name,
        'screen_class': screenClass,
      }),
      warn: _guard.warn,
    );
    return nativeAnalytics.logScreenView(
      screenName: name,
      screenClass: screenClass,
    );
  });

  /// Connects everything that is logged from now on with a user of your app.
  /// `null` ends that, for example after signing out.
  ///
  /// Use an id that says nothing to others, such as the one of Firebase Auth.
  /// Google forbids an email address or a phone number.
  ///
  /// Fails with [AnalyticsErrorCode.invalidValue] when [id] is empty or has
  /// more than 256 characters.
  @awaitNotRequired
  Future<AnalyticsResult<void>> setUserId(String? id) => _guard.run(() {
    checkUserId(id);
    return nativeAnalytics.setUserId(id: id);
  });

  /// Describes the user, to compare groups of users in the reports. `null`
  /// removes the property.
  ///
  /// It stays until it is changed, also after a restart of the app. An app can
  /// have 25 different properties. Nobody checks that here.
  ///
  /// The [name] has at most 24 characters. It follows the rules of an event,
  /// but the plugin only takes letters from `a` to `z`. The [value] has at most
  /// 36. Otherwise it fails with [AnalyticsErrorCode.invalidName],
  /// [AnalyticsErrorCode.reservedName] or [AnalyticsErrorCode.invalidValue].
  /// Apple platforms ignore an empty [value].
  @awaitNotRequired
  Future<AnalyticsResult<void>> setUserProperty(
    String name, {
    required String? value,
  }) => _guard.run(() {
    checkUserProperty(name, value: value);
    return nativeAnalytics.setUserProperty(name: name, value: value);
  });

  /// Tells Google what the user agreed to. `null` leaves that part as it is.
  ///
  /// [analyticsStorage] is about ids that tell one device from another,
  /// [adStorage] the same for ads, [adUserData] about sending data of the user
  /// to Google for ads, and [adPersonalization] about ads that fit the user.
  ///
  /// Android and Apple platforms remember it. The web does not, and there the
  /// first call of any method starts Analytics. So on the web, call nothing
  /// before the user has agreed, and call this at every start after that.
  ///
  /// Without consent Analytics goes on, with less data: use [setCollection] to
  /// send nothing at all.
  ///
  /// Look at the result: the user has to get what they chose.
  Future<AnalyticsResult<void>> setConsent({
    bool? analyticsStorage,
    bool? adStorage,
    bool? adUserData,
    bool? adPersonalization,
  }) => _guard.run(
    () => nativeAnalytics.setConsent(
      analyticsStorageConsentGranted: analyticsStorage,
      adStorageConsentGranted: adStorage,
      adUserDataConsentGranted: adUserData,
      adPersonalizationSignalsConsentGranted: adPersonalization,
    ),
  );

  /// Switches collection on or off, for this package and for everything that
  /// Analytics logs by itself.
  ///
  /// Android and Apple platforms remember it, and it wins over the settings in
  /// `AndroidManifest.xml` and `Info.plist`. The web does not remember it, and
  /// there the first call of any method starts Analytics, also this one. So on
  /// the web, call nothing before the user has agreed, and call this at every
  /// start after that.
  ///
  /// Analytics is on after installing, and logs before your code runs. The
  /// README says how to start with collection switched off.
  ///
  /// Look at the result: the user has to get what they chose.
  Future<AnalyticsResult<void>> setCollection({required bool enabled}) =>
      _guard.run(() => nativeAnalytics.setAnalyticsCollectionEnabled(enabled));
}
