// The limits of Firebase. An event that breaks one is dropped by the SDK, or
// loses a parameter, and the app is not told.
//
// Only what no platform and no plan accepts is refused. For what depends on the
// plan there is a warning, because nothing tells the app which plan it has.
//
// Sources: https://support.google.com/analytics/answer/9267744 (the limits),
// .../11202874 (Analytics 360), .../13316687 (names), and the code of
// play-services-measurement 24.0.0 and GoogleAppMeasurement 13.3.0. Both count
// characters as Unicode code points.

import 'dart:math';

import 'package:wonzy_firebase_analytics/src/analytics_error.dart';
import 'package:wonzy_firebase_analytics/src/analytics_event.dart';

/// Something that breaks a limit. Thrown by the checks, and turned into an
/// [AnalyticsError] with the stack trace of the call.
final class AnalyticsProblem implements Exception {
  /// Describes a problem. The [message] must not have a value in it, nor a name
  /// that breaks the rules.
  const AnalyticsProblem(this.code, this.message);

  /// What the caller gets to switch on.
  final AnalyticsErrorCode code;

  /// What is wrong, for a developer.
  final String message;
}

const _maxNameLength = 40;
const _maxUserPropertyNameLength = 24;
const _maxUserPropertyLength = 36;
const _maxUserIdLength = 256;

/// With Analytics 360. The SDKs never accept more.
const _maxParameters = 100;
const _maxTextLength = 500;

/// Without Analytics 360.
const _standardParameters = 25;
const _standardTextLength = 100;

/// Texts about a web page that may be longer, in every plan.
const _webTextLengths = {
  'page_title': 300,
  'page_referrer': 420,
  'page_location': 1000,
};

const _reservedPrefixes = ['firebase_', 'google_', 'ga_'];

/// Without the ones that start with a reserved prefix.
///
/// The documentation, the plugin and the SDK have different lists. This is all
/// of them, and the plugin throws for most of them on every platform.
const _reservedEvents = {
  'ad_activeview',
  'ad_click',
  'ad_exposure',
  'ad_query',
  'ad_reward',
  'adunit_exposure',
  'app_background',
  'app_clear_data',
  'app_exception',
  'app_install',
  'app_remove',
  'app_store_refund',
  'app_store_subscription_cancel',
  'app_store_subscription_convert',
  'app_store_subscription_renew',
  'app_uninstall',
  'app_update',
  'app_upgrade',
  'dynamic_link_app_open',
  'dynamic_link_app_update',
  'dynamic_link_first_open',
  'error',
  'first_open',
  'first_visit',
  'in_app_purchase',
  'notification_dismiss',
  'notification_foreground',
  'notification_open',
  'notification_receive',
  'notification_send',
  'os_update',
  'session_start',
  'session_start_with_rollout',
  'user_engagement',
};

/// See [_reservedEvents]. Without `last_advertising_id_reset`, which is too
/// long for a user property anyway.
const _reservedUserProperties = {
  'first_open_after_install',
  'first_open_time',
  'first_visit_time',
  'last_deep_link_referrer',
  'last_gclid',
  'lifetime_user_engagement',
  'non_personalized_ads',
  'session_id',
  'session_number',
  'session_user_engagement',
  'user_id',
};

const _screenTexts = {'screen_name', 'screen_class'};

/// Letters and digits of every language, with their accents.
final _name = RegExp(r'^\p{L}[\p{L}\p{M}\p{N}_]*$', unicode: true);

/// The plugin throws for any other name of a user property.
final _asciiName = RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*$');

/// Both SDKs want three letters. They do not look the code up.
final _currency = RegExp(r'^[a-zA-Z]{3}$');

/// The parameters of [event] that have a value.
///
/// Throws an [AnalyticsProblem] when the event breaks a limit. Calls [warn]
/// with what Analytics may leave out of it, without an error.
Map<String, Object> checkEvent(
  AnalyticsEvent event, {
  required void Function(String message) warn,
}) {
  final name = event.name;
  _checkName(
    'The event name',
    name,
    maxLength: _maxNameLength,
    reserved: _reservedEvents,
  );

  final parameters = <String, Object>{};
  var position = 0;
  for (final MapEntry(key: parameter, :value) in event.parameters.entries) {
    position++;
    // The name can be wrong because it is made of data, so it is not told.
    _checkName(
      'Event "$name": the name of parameter $position',
      parameter,
      maxLength: _maxNameLength,
    );
    final what = 'Event "$name": "$parameter"';
    switch (value) {
      case null:
        continue;
      // Android ignores the whole event, and Apple platforms the parameter.
      case '' when name == 'screen_view' && _screenTexts.contains(parameter):
        throw AnalyticsProblem(
          AnalyticsErrorCode.invalidValue,
          '$what is empty.',
        );
      case String():
        final standard = _webTextLengths[parameter] ?? _standardTextLength;
        _checkText(what, value, maxLength: max(standard, _maxTextLength));
        final length = value.runes.length;
        if (length > standard) {
          warn(
            '$what has $length characters. Without Analytics 360 the limit is '
            '$standard, and Analytics leaves the parameter out.',
          );
        }
      case num():
        break;
      default:
        throw AnalyticsProblem(
          AnalyticsErrorCode.invalidValue,
          '$what is a ${value.runtimeType}. Only a String or a num can be '
          'sent.',
        );
    }
    parameters[parameter] = value;
  }

  final count = parameters.length;
  if (count > _maxParameters) {
    throw AnalyticsProblem(
      AnalyticsErrorCode.tooManyParameters,
      'Event "$name" has $count parameters. The limit is $_maxParameters.',
    );
  }
  if (count > _standardParameters) {
    warn(
      'Event "$name" has $count parameters. Without Analytics 360 the limit is '
      '$_standardParameters, and Analytics leaves the others out.',
    );
  }
  if (name == 'purchase' &&
      parameters.containsKey('value') &&
      !_currency.hasMatch('${parameters['currency']}')) {
    warn(
      'Event "purchase" has a "value" without a "currency" of three letters, '
      'such as "EUR". Analytics leaves the value out.',
    );
  }
  return parameters;
}

/// Throws an [AnalyticsProblem] when [id] breaks a limit.
void checkUserId(String? id) {
  if (id == null) return;
  if (id.isEmpty) {
    throw const AnalyticsProblem(
      AnalyticsErrorCode.invalidValue,
      'The user id is empty. Use null to remove it.',
    );
  }
  _checkText('The user id', id, maxLength: _maxUserIdLength);
}

/// Throws an [AnalyticsProblem] when a user property breaks a limit.
void checkUserProperty(String name, {required String? value}) {
  _checkName(
    'The name of the user property',
    name,
    maxLength: _maxUserPropertyNameLength,
    reserved: _reservedUserProperties,
    isAscii: true,
  );
  if (value == null) return;
  _checkText('User property "$name"', value, maxLength: _maxUserPropertyLength);
}

/// The text itself is not told.
void _checkText(String what, String text, {required int maxLength}) {
  final length = text.runes.length;
  if (length <= maxLength) return;
  throw AnalyticsProblem(
    AnalyticsErrorCode.invalidValue,
    '$what has $length characters. The limit is $maxLength.',
  );
}

void _checkName(
  String what,
  String name, {
  required int maxLength,
  Set<String> reserved = const {},
  bool isAscii = false,
}) {
  final length = name.runes.length;
  if (length > maxLength) {
    throw AnalyticsProblem(
      AnalyticsErrorCode.invalidName,
      '$what has $length characters. The limit is $maxLength.',
    );
  }
  if (!(isAscii ? _asciiName : _name).hasMatch(name)) {
    throw AnalyticsProblem(
      AnalyticsErrorCode.invalidName,
      isAscii
          ? '$what must start with a letter from a to z, and have only such '
                'letters, digits and underscores.'
          : '$what must start with a letter, and have only letters, digits '
                'and underscores.',
    );
  }
  for (final prefix in _reservedPrefixes) {
    if (name.startsWith(prefix)) {
      throw AnalyticsProblem(
        AnalyticsErrorCode.reservedName,
        '$what starts with "$prefix". Firebase keeps that for itself.',
      );
    }
  }
  if (reserved.contains(name)) {
    throw AnalyticsProblem(
      AnalyticsErrorCode.reservedName,
      '$what is "$name". Firebase keeps that for itself.',
    );
  }
}
