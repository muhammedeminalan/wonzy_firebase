# 0006 — Products with native side effects are companion packages

**Status:** Accepted for now (2027-01-01, `WF-90`, #73). The owner had asked for the work to go on
without questions, so it was decided on their behalf. Nothing of it is published yet: until a
companion is on pub.dev it can be changed without breaking anybody.

## Context

ADR-0001 puts Firestore, Auth and Storage in one package and leaves the other products to this
decision. Seven are open: Functions, Remote Config, App Check, Messaging, Analytics, Crashlytics
and Realtime Database.

In Flutter a dependency is installed as a whole. The native code of every plugin that a package
depends on goes into every app that installs the package, whether its Dart code is imported or
not. So the question is not only "how large is it" but also "what does it do in an app that never
calls it".

## Options

**A. Everything in `wonzy_firebase`.** One version, one changelog, one release. Every user gets
every plugin, permission and side effect.

**B. Companion packages.** `wonzy_firebase` keeps the products that are cheap and silent. Each
other product gets its own package, installed only by the apps that use it. More packages to
version, test and release.

## Numbers

### Size

| Dependencies | Android APK | Android download | iOS app | iOS zip | Dart packages |
|---|---|---|---|---|---|
| No Firebase | 13.39 | 6.40 | 12.37 | 5.40 | 8 |
| `firebase_core` | 13.56 (+0.17) | 6.51 (+0.11) | 12.82 (+0.45) | 5.57 (+0.17) | 13 |
| and `cloud_firestore` | 14.54 (+0.98) | 7.40 (+0.89) | 26.01 (+13.19) | 10.69 (+5.12) | 18 |
| and `firebase_auth`, `firebase_storage`: **the base** | 15.11 (+0.56) | 7.96 (+0.55) | 28.15 (+2.13) | 11.48 (+0.80) | 33 |
| Base and Functions | 15.28 (+0.18) | 8.12 (+0.16) | 28.30 (+0.16) | 11.55 (+0.07) | 36 |
| Base and Remote Config | 15.14 (+0.03) | 7.99 (+0.03) | 28.46 (+0.31) | 11.60 (+0.12) | 36 |
| Base and Messaging | 15.21 (+0.10) | 8.06 (+0.11) | 28.62 (+0.48) | 11.65 (+0.17) | 36 |
| Base and Crashlytics | 15.32 (+0.21) | 8.15 (+0.20) | 28.83 (+0.68) | 11.74 (+0.25) | 36 |
| Base and Realtime Database | 15.22 (+0.11) | 8.06 (+0.10) | 28.97 (+0.82) | 11.78 (+0.30) | 36 |
| Base and Analytics | 15.52 (+0.41) | 8.36 (+0.41) | 29.59 (+1.44) | 11.95 (+0.46) | 36 |
| Base and App Check | 15.16 (+0.05) | 8.00 (+0.04) | 29.79 (+1.65) | 12.05 (+0.56) | 36 |
| Base and all seven | 16.09 (+0.99) | 8.91 (+0.95) | 33.45 (+5.31) | 13.33 (+1.84) | 54 |
| **Base, Functions and Remote Config** (the recommendation) | 15.30 (+0.19) | 8.14 (+0.19) | 28.62 (+0.47) | 11.67 (+0.18) | 39 |

A companion without `wonzy_firebase`, compared with `firebase_core` alone:

| Dependencies | Android APK | Android download | iOS app | iOS zip |
|---|---|---|---|---|
| Messaging | 13.87 (+0.32) | 6.74 (+0.23) | 13.41 (+0.59) | 5.78 (+0.21) |
| Crashlytics | 13.79 (+0.23) | 6.73 (+0.22) | 13.55 (+0.73) | 5.84 (+0.27) |
| Realtime Database | 13.85 (+0.29) | 6.72 (+0.21) | 14.06 (+1.24) | 6.03 (+0.46) |
| Analytics | 14.18 (+0.62) | 7.04 (+0.53) | 14.38 (+1.56) | 6.08 (+0.51) |

All sizes are in MB of 1,000,000 bytes. The numbers in brackets compare with the base, and in the
first rows with the row above. They come from unrounded values.

**Method.** One app made with `flutter create`, whose `main` only calls
`runApp(const SizedBox.shrink())`. Only the dependency list changed between builds, always with
the same lock file. Measured on 2027-01-01 with Flutter 3.50.0, Xcode 27.3, Swift Package Manager,
Firebase iOS SDK 13.3.0 and Android BoM 35.3.0.

- **Android APK:** `flutter build apk --release --target-platform android-arm64`, R8 on (the
  default), unsigned. **Download** is the estimate of `apkanalyzer apk download-size`.
- **iOS app:** `flutter build ios --release --no-codesign`, then the symbols removed with
  `strip -rSTx`, as an archive build does. **Zip** is that app compressed. It stands for the
  download; the App Store number can differ. Before the symbols are removed the app is larger: 12.40
  MB without Firebase, 41.13 with the base and 50.30 with everything.
- Firebase is linked into the executable, which grows from 0.07 MB to 15.63 (base) and 20.75 (all).
  The `Frameworks` folder, mostly Flutter itself, stays between 12.2 and 12.6 MB.
- The app without Firebase and the base were built twice. All sizes were equal to the byte.

Not measured: the sizes that the App Store and Google Play report, because they need a signed
upload. macOS, web and Windows. Start-up time and memory. App Check without the reCAPTCHA SDK, which
the plugin offers through the build variable `FIREBASE_APP_CHECK_WITHOUT_RECAPTCHA`: that build
failed twice, so how much of the 1.65 MB it saves is unknown.

### What an app gets without calling anything

| Product | Permissions added to the Android manifest | Runs by itself |
|---|---|---|
| Functions | `WAKE_LOCK`, `c2dm.permission.RECEIVE` (through `firebase-iid`) | Nothing |
| Remote Config | None | Android: reads its stored values from disk. No request |
| Realtime Database | None | Nothing |
| App Check | None | iOS: a DeviceCheck provider is active from the start, see below |
| Messaging | `POST_NOTIFICATIONS`, `WAKE_LOCK`, `c2dm.permission.RECEIVE` | [Registers the app instance at startup][msg]. iOS: also registers with APNs and can take over the notification center delegate. Android: 9 more manifest components |
| Analytics | `AD_ID`, `ACCESS_ADSERVICES_AD_ID`, `ACCESS_ADSERVICES_ATTRIBUTION`, `BIND_GET_INSTALL_REFERRER_SERVICE`, `WAKE_LOCK` | [Logs events and user properties without any code][analytics]. Android: 3 more manifest components |
| Crashlytics | None | [Collects crash reports of all users][crashlytics]. Android: 4 more manifest components |

Permissions come from the merged manifests of the builds above, compared with the build of
Firestore, Auth and Storage, which already has `INTERNET` and `ACCESS_NETWORK_STATE`. The right
column comes from the official documentation where a link is given, otherwise from the source of
the plugins and SDKs. None of it was observed on a device.

"By itself" means: after Firebase is initialized, which every user of this package does. Analytics,
Messaging and Crashlytics can be switched off in `Info.plist` and `AndroidManifest.xml`, but then
every user of `wonzy_firebase` would have to know that.

**App Check on iOS.** The provider factory of `firebase_app_check` is installed before Firebase is
configured, and it uses DeviceCheck until `activate()` is called. Firestore asks App Check for a
token whenever App Check is present. An app that never wanted App Check would therefore ask for
DeviceCheck tokens, and log a warning whenever that fails.

### Requirements

The minimum versions do not separate the products. All eleven plugins declare iOS 15.0, macOS 11.0
(Swift Package Manager) and Android `minSdk` 24, and these versions need Flutter 3.44. The package
supports 3.38.1, so every new dependency needs a range that includes older versions, as
`cloud_firestore` has.

| Plugin | Version | Platforms besides Android, iOS and macOS | Setup in the user's project |
|---|---|---|---|
| `cloud_functions` | 7.2.0 | web | None |
| `firebase_remote_config` | 7.2.0 | web, Windows | [Keychain Sharing on macOS; Analytics, only to target by user property or audience][rc] |
| `firebase_database` | 13.2.0 | web, Windows | None |
| `firebase_app_check` | 0.5.3 | web, Windows | [Register each app in the console][appcheck]; [App Attest capability and entitlement][attest]; [debug tokens for simulators and CI][debug] |
| `firebase_messaging` | 17.2.0 | web | [Push capability, two background modes, APNs key][msg]; [a Notification Service Extension for images][msgimg]; a service worker on web |
| `firebase_analytics` | 13.2.0 | web | None to start. The app needs consent where the law asks for it, and answers in the [App Store][iosdata] and [Play][androiddata] data forms |
| `firebase_crashlytics` | 6.2.0 | none | [Gradle plugin on Android][crsetup], symbol upload, two error handlers |

Each plugin adds three Dart packages (Crashlytics: two and `stack_trace`): itself, its platform
interface and its web part. `cloud_firestore` 7.3.0, `firebase_auth` 7.2.0, `firebase_storage`
14.2.0 and `firebase_core` 5.3.0 were the base.

## Decision

Option B. A product stays in `wonzy_firebase` only if **all** of this is true:

1. It adds at most 0.5 MB to the APK and to the iOS app.
2. It works without native setup on Android and iOS.
3. It sends nothing and changes nothing until the app calls it.

| Product | Size | Setup | Silent | Where |
|---|---|---|---|---|
| Functions | yes | yes | yes | `wonzy_firebase`, entry point `functions.dart` |
| Remote Config | yes | yes | yes | `wonzy_firebase`, entry point `remote_config.dart` |
| Realtime Database | **no**, iOS | yes | yes | `wonzy_firebase_database` |
| App Check | **no**, iOS | **no** | **no** | A guide, no package |
| Messaging | yes | **no** | **no** | `wonzy_firebase_messaging` |
| Analytics | **no**, iOS | yes | **no** | `wonzy_firebase_analytics` |
| Crashlytics | **no**, iOS | **no** | **no** | A guide, no package |

App Check and Crashlytics fit neither side. `activate()` is one call, and
`FireConfig.onUnexpectedError` needs three lines in the app. A package around that would add a
dependency and a version to keep in step, and no behaviour. Both get a guide whose code is compiled
by a test. If one of them needs real logic later, it becomes a companion then.

Two results differ from the roadmap's starting point:

- **App Check** stays outside, less for its size than because it changes the requests of apps that
  never call it.
- **Realtime Database** is the only product that the size limit alone decides, and the limit is a
  judgement. Two things tip it. An app that uses only Realtime Database would otherwise install
  Firestore too: 28.97 instead of 14.06 MB on iOS. And adding a plugin to `wonzy_firebase` later
  breaks nobody, while removing one is a breaking change, so in doubt a product starts outside.

Messaging shows that size is not the main argument: it is one of the smallest, and the one with the
most side effects.

### A small core package

A companion needs `FireResult` and `FireError`. Three ways:

| Way | Result |
|---|---|
| Depend on `wonzy_firebase` | An app that wants only Messaging also gets Firestore, Auth and Storage: 28.62 instead of 13.41 MB on iOS, 15.21 instead of 13.87 MB on Android. Not acceptable. |
| Copy the types into each companion | Two different `FireResult` types in one app, and an import conflict. Not acceptable. |
| A package `wonzy_firebase_core` | One more package, no native code |

Decision: **`wonzy_firebase_core`**, pure Dart, with `FireResult`, `FireSuccess`, `FireFailure`,
`FireError`, and `PageResult` with `PageCursor`, which Realtime Database needs too. These are about
170 lines that import only `meta`. Anything else moves there when a second package needs it.

```
wonzy_firebase_core          meta
  ├─ wonzy_firebase          cloud_firestore, firebase_auth, firebase_storage,
  │                          cloud_functions, firebase_remote_config
  ├─ wonzy_firebase_messaging    firebase_messaging
  ├─ wonzy_firebase_analytics    firebase_analytics
  └─ wonzy_firebase_database     firebase_database
```

No companion depends on `wonzy_firebase` or on another companion. `wonzy_firebase` does not depend
on or re-export a companion: that would bring the native code back. All names were free on pub.dev on
2027-01-01.

## Consequences

**For users**
- They install what they use: `flutter pub add wonzy_firebase wonzy_firebase_messaging`.
- One import per product, as today: `package:wonzy_firebase/functions.dart`,
  `package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart`. Each companion exports the core
  types, and `package:wonzy_firebase/core.dart` keeps exporting them, so nobody imports
  `wonzy_firebase_core` and existing code does not change.
- The README of `wonzy_firebase` says that Functions and Remote Config are always installed, and
  lists the two permissions that Functions adds.
- Wiring across packages is the app's job. Unexpected errors reach Crashlytics through
  `FireConfig.onUnexpectedError`, which exists already.

**For maintainers**
- Packages grow from two to six. `wonzy_firebase_core` comes first, before anything is published, so
  that `FireResult` never moves from one published package to another.
- pub.dev needs the first version of every package published by hand by the owner, then automated
  publishing switched on for it. `publish.yml` needs its tag pattern.
- `tool/check.sh` and the package score job already loop over `packages/*`. The job for the lowest
  allowed dependencies tests only `wonzy_firebase` and must learn the others.
- Release order: core, then the packages that depend on it.

**Version constraints**
- Companions have their own version numbers and depend on `wonzy_firebase_core: ^x.y.z`. Before
  1.0.0 a new minor version of core breaks that range, so additions to core are patch releases.
- A breaking change in core forces a release of every package, and an app cannot upgrade until all
  the packages it uses are out. Core stays small for this reason.
- FlutterFire plugins share one `firebase_core`. When its major version changes, all packages widen
  their ranges in one pull request and are released together.

## What the owner can still change

1. The limit of 0.5 MB. With 1 MB, Realtime Database would be in `wonzy_firebase`.
2. Guides instead of packages for App Check and Crashlytics.

## When to revisit

- FlutterFire or Flutter lets an app leave out the native code of a plugin it does not use.
- Somebody wants Auth or Storage without Firestore. Firestore alone adds 13.19 MB to an iOS app,
  more than all seven products of this ADR together (5.31). With a core package that split becomes
  possible too. It would change ADR-0001 and needs its own ADR, best before 1.0.0.
- App Check stops acting before `activate()`, or a product in `wonzy_firebase` starts to break one
  of the three rules. Measure again at each major version of FlutterFire.
- Releasing six packages takes more time than it saves the users.

[analytics]: https://firebase.google.com/docs/analytics/flutter/get-started
[androiddata]: https://firebase.google.com/docs/android/play-data-disclosure
[appcheck]: https://firebase.google.com/docs/app-check/flutter/default-providers
[attest]: https://firebase.google.com/docs/app-check/ios/app-attest-provider
[crashlytics]: https://firebase.google.com/docs/crashlytics/flutter/customize-crash-reports
[crsetup]: https://firebase.google.com/docs/crashlytics/flutter/get-started
[debug]: https://firebase.google.com/docs/app-check/flutter/debug-provider
[iosdata]: https://firebase.google.com/docs/ios/app-store-data-collection
[msg]: https://firebase.google.com/docs/cloud-messaging/flutter/get-started
[msgimg]: https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages
[rc]: https://firebase.google.com/docs/remote-config/flutter/get-started
