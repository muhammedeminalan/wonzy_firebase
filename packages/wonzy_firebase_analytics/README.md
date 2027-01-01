# wonzy_firebase_analytics

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_analytics/README.tr.md)

Firebase Analytics for Flutter with events that are declared once, and that tell you when something
is wrong with them. Analytics itself does not: an event with a name that is too long is gone, and a
text of 101 characters disappears from its event, without an exception and without a hint in your
code.

It belongs to
[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase)
and works without it.

| Android | iOS | macOS | Web | Windows | Linux |
|---|---|---|---|---|---|
| Yes | Yes | Yes | Yes | No: calls return `unsupportedPlatform` | No: Firebase itself does not start |

**Read [what it does by itself](#what-it-does-by-itself) before you install it.** Analytics starts
to collect data as soon as the app starts, without a line of code.

**On this page:**
[Quick start](#quick-start) ·
[Every call](#every-call) ·
[When logging fails](#when-logging-fails) ·
[What Analytics leaves out all the same](#what-analytics-leaves-out-all-the-same) ·
[Screens](#screens) ·
[The user](#the-user) ·
[What it does by itself](#what-it-does-by-itself) ·
[Start with collection switched off](#start-with-collection-switched-off) ·
[Everything else](#everything-else)

## Quick start

```sh
flutter pub add wonzy_firebase_analytics firebase_analytics firebase_core
```

```dart
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:wonzy_firebase_analytics/wonzy_firebase_analytics.dart';
```

Declare each event once. A constant is enough when it has no parameters. Otherwise write a class
whose constructor names them, so nobody can misspell or forget one:

```dart
const searchOpened = AnalyticsEvent('search_opened');

final class ClubJoined extends AnalyticsEvent {
  ClubJoined({required String kind, required int members})
    : super('club_joined', {'kind': kind, 'members': members});
}
```

Create one `WonzyAnalytics` and share it:

```dart
final analytics = WonzyAnalytics(
  FirebaseAnalytics.instance,
  onUnexpectedError: (error) => report(error, error.stackTrace),
);
```

```dart
analytics.log(searchOpened);
analytics.log(ClubJoined(kind: 'chess', members: 12));
```

## Every call

| Call | What it does | Limits. Beyond them nothing is sent |
|---|---|---|
| `log(event)` | Sends an `AnalyticsEvent` with its `name` and `parameters` | See below |
| `logScreenView(name, screenClass: ...)` | Says that the user sees this screen | Texts of 1 to 500 characters |
| `setUserId(id)` | Connects what follows with a user of your app | 1 to 256 characters |
| `setUserProperty(name, value: ...)` | Describes the user, to compare groups | A name of at most 24 characters, a value of at most 36 |
| `setConsent(...)` | Tells Google what the user agreed to | |
| `setCollection(enabled: ...)` | Switches everything on or off | |

Each returns an `AnalyticsResult`, short for `FireResult<T, AnalyticsError>`. For an event:

- A name has 1 to 40 letters, digits and `_`, and starts with a letter. Letters of every language are
  fine. `Share` and `share` are two events. The same is true for the name of a parameter.
- Names cannot start with `firebase_`, `google_` or `ga_`, and some are taken, such as `error` and
  `session_start`.
- A value is a text or a number. Send 1 and 0 for a `bool`. A parameter that is `null` is left out.

The name of a user property follows the same rules, but with the letters from a to z only. Some names
are taken here too, such as `user_id`.

## When logging fails

Logging never breaks the app. No call throws, no future ends with an error, and the linter does not
ask for `await`. Your user does not care about an event, so there is nothing to show.

You do care, because each failure is a bug in the app. So an `AnalyticsError` goes to
`onUnexpectedError`. Without that, a debug build prints it:

```text
AnalyticsError(invalidValue, message: Event "club_joined": "isNew" is a bool. Only a String or a num can be sent.)
```

| Code | Reason |
|---|---|
| `invalidName` | A name is empty or too long, does not start with a letter, or has something else in it than letters, digits and `_` |
| `reservedName` | The name or its start, such as `firebase_`, belongs to Firebase |
| `tooManyParameters` | More than 100 |
| `invalidValue` | A text is too long, a user id or the name of a screen is empty, or a value is neither a text nor a number |
| `unsupportedPlatform` | The app runs on Windows. Expected, so it is not reported |
| `unknown` | The SDK threw something. Look at `message` and `cause` |

These are the values of `AnalyticsErrorCode`, in the `code` of the error. `isUnexpected` is true for
all but `unsupportedPlatform`. For a mistake that this package finds, `message` names the event, the
parameter or the user property, and for a wrong event `stackTrace` leads to the line that logged it.
For `unknown`, `message` is the text of the SDK, and `cause` is `null` when the exception is not from
Firebase.

- **A failure means that nothing was sent.** Analytics would send the event without the wrong
  parameter, and your report would have a hole.
- **A success means that the SDK has the event.** It is sent later, also after being offline. Nobody
  says whether it arrived. To see events arrive, use the
  [DebugView](https://firebase.google.com/docs/analytics/debugview).
- **The error has no data of your user.** It names the event and the parameter, and never a value.
  Only the text of the SDK, with `unknown`, is passed on as it is. A name that breaks the rules is not
  in it either, because it can be made of data.

## What Analytics leaves out all the same

Some limits depend on your plan, and the app cannot know which one you have. An event over such a
limit is sent, and Analytics leaves a part of it out, in silence:

| | Without Analytics 360 | With it. More is a failure |
|---|---|---|
| Parameters of an event | 25 | 100 |
| Characters of a text | 100 | 500 |

Three texts about a web page may be longer without Analytics 360 too: `page_title` 300 characters,
`page_referrer` 420, and `page_location` 1000.

- **A debug build prints a warning** for both. A release build says nothing. So cut a text that can be
  long, such as one that the user typed, when you declare the event.
- **A `value` needs a `currency`** of three letters, such as `EUR`. Without it, Analytics removes the
  value of a `purchase` and of each event that you mark as a key event, and your revenue is missing. A
  debug build warns about a `purchase`. It does not know your key events.
- **Different names are counted.** The app of one user can send 500 names of events, or 2,000 with
  Analytics 360. On the web there is no limit. A project can have 25 user properties, or 100.

The rest is in the documentation of `AnalyticsEvent`.

## Screens

Firebase has an observer for the routes of a navigator. It is used as it is:

```dart
final observer = FirebaseAnalyticsObserver(
  analytics: analytics.nativeAnalytics,
  // All clubs are one screen: '/clubs/x7Qz' becomes '/clubs'.
  nameExtractor: (route) => route.name?.split('/').take(2).join('/'),
);
```

Put it into `navigatorObservers` of your `MaterialApp`. Without `nameExtractor` it sends the whole
name of a route, with every id in it.

What has no route, such as a tab, you log yourself:

```dart
analytics.logScreenView('clubs', screenClass: 'ClubsTab');
```

Analytics also logs a screen by itself when the app starts. In a Flutter app that is the one native
view, which tells nothing. The table below says how to switch it off.

## The user

```dart
analytics.setUserId(userId);
analytics.setUserProperty('favorite_kind', value: 'chess');
```

`null` removes them. Do it when the user signs out. Google
[forbids](https://support.google.com/analytics/answer/6366371) data that identifies a person, such
as an email address, in an event, an id or a property. Nobody checks that for you.

## What it does by itself

Installing the package is enough for the following, because the SDK starts with Firebase:

- It [logs events](https://support.google.com/analytics/answer/9234069) such as the first start,
  each session, each update of the app and the time spent in it, with the model of the device, the
  language and the country.
- On Android it adds permissions to your app, among them the one for the advertising ID
  (`com.google.android.gms.permission.AD_ID`). You have to declare it in the Play Console.
- Your answers in the [App Store](https://firebase.google.com/docs/ios/app-store-data-collection) and
  [Google Play](https://firebase.google.com/docs/android/play-data-disclosure) data forms change.
- The app grows by about 0.6 MB on Android and 1.6 MB on iOS, and by a little less next to Firestore,
  Auth and Storage.

## Start with collection switched off

Where the law asks for consent, nothing may be collected before the user has agreed. Code is too late
for that on Android, iOS and macOS, so switch it off in the files of the app.

`android/app/src/main/AndroidManifest.xml`, inside `<application>`:

```xml
<meta-data android:name="firebase_analytics_collection_enabled" android:value="false" />
```

`ios/Runner/Info.plist` and `macos/Runner/Info.plist`:

```xml
<key>FIREBASE_ANALYTICS_COLLECTION_ENABLED</key>
<false/>
```

Then switch it on when the user agrees, and off when they change their mind:

```dart
Future<bool> saveChoice({required bool agreed}) async {
  final consent = await analytics.setConsent(
    analyticsStorage: agreed,
    adStorage: false,
    adUserData: false,
    adPersonalization: false,
  );
  final collection = await analytics.setCollection(enabled: agreed);
  return consent.isSuccess && collection.isSuccess;
}
```

These two are worth an `await`: when they fail, the user does not get what they chose.

- On Android, iOS and macOS the device remembers both, and they win over the files. Call them when
  the choice changes.
- On the web nothing is remembered, and Analytics starts with the first call of any method, also of
  `setCollection`. So call nothing before the user has agreed, and call `saveChoice` at every start
  after that. When they change their mind, call it once more, and nothing from the next start on.
- `setConsent` alone does not stop Analytics. It sends
  [less data](https://developers.google.com/tag-platform/security/guides/app-consent) without
  consent. Only `setCollection` switches it off.

More can be switched off in the same files:

| What | Android | iOS and macOS |
|---|---|---|
| The screen of the native view | `google_analytics_automatic_screen_reporting_enabled` | `FirebaseAutomaticScreenReportingEnabled` |
| The advertising ID | `google_analytics_adid_collection_enabled` | See below |
| Personalized ads | `google_analytics_default_allow_ad_personalization_signals` | `GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_PERSONALIZATION_SIGNALS` |

On iOS, the part that reads the advertising ID can be left out of the build. An app with Swift Package
Manager sets the variable `FIREBASE_ANALYTICS_WITHOUT_ADID=true` while it builds. An app with
CocoaPods has `$FirebaseAnalyticsWithoutAdIdSupport = true` at the top of its `Podfile`. Neither of
them works for the other.

This is not legal advice. The
[documentation](https://firebase.google.com/docs/analytics/configure-data-collection) of Firebase has
more about each of them.

## Everything else

`analytics.nativeAnalytics` is the instance of the SDK. Use it for a shop, which sends lists of
items, or to delete the data of a device with `resetAnalyticsData`. Its calls are not checked, and
they can throw.

## Türkçe

Flutter için Firebase Analytics: event'ler bir kez tanımlanır. Kurala uymadığı için Analytics'in sessizce
atacağı bir event'i, parametreyi ya da user property'yi bu paket size söyler.

**Analytics, siz tek satır kod yazmadan, uygulama açılır açılmaz veri toplamaya başlar.** Bunu nasıl
kapatacağınızı, hataları ve sınırları
**[Türkçe sayfanın tamamı](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_analytics/README.tr.md)**
anlatıyor. Bu bölüm kısa bir özet.

```sh
flutter pub add wonzy_firebase_analytics firebase_analytics firebase_core
```

```dart
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:wonzy_firebase_analytics/wonzy_firebase_analytics.dart';
```

Her event'i bir kez tanımlayın:

```dart
const searchOpened = AnalyticsEvent('search_opened');

final class ClubJoined extends AnalyticsEvent {
  ClubJoined({required String kind, required int members})
    : super('club_joined', {'kind': kind, 'members': members});
}
```

Tek bir `WonzyAnalytics` oluşturun ve her yerde onu kullanın:

```dart
final analytics = WonzyAnalytics(
  FirebaseAnalytics.instance,
  onUnexpectedError: (error) => report(error, error.stackTrace),
);
```

```dart
analytics.log(searchOpened);
analytics.log(ClubJoined(kind: 'chess', members: 12));
```

## License

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Not affiliated
with or endorsed by Google.
