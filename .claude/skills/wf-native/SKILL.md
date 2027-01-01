---
name: wf-native
description: When native Swift or Kotlin code is justified and how it is written and tested. Use when a task seems to need platform channels, Pigeon, an app extension or a performance fix in native code.
---

# Native code

## Is it justified?
FlutterFire already calls the native Firebase SDKs. Rewriting those calls adds a second
bridge and two more platforms to maintain. Answer in the plan:

1. Which user-visible need has no Dart or FlutterFire API? Link the docs that show it.
2. Is there a maintained package that does only this?
3. For performance: what was measured, on which device, with which numbers, and what gain
   does a prototype show?

Without an answer to 1 or 3, do not write native code. With one, write an ADR.

Likely yes: iOS badge count, a Notification Service Extension for images, background uploads.
Likely no: queries, writes, auth calls, image compression.

## How
- Messaging and its native code are decided in `WF-90`. Turning the main package into a
  plugin affects every user, so prefer a companion package.
- Typed channels with [Pigeon](https://pub.dev/packages/pigeon). Commit generated code; CI checks it is current.
- Swift with Swift Package Manager and CocoaPods support; Kotlin with coroutines. Check the
  current Flutter plugin docs, this area changes.
- Platform errors become a `FireError`. No crash, no raw `PlatformException`.
- Unsupported platforms return a documented failure, not `MissingPluginException`.
- Minimum OS versions are not raised above what FlutterFire requires.
- App extensions cannot be installed by a package: ship a guide with exact Xcode steps.

## Tests
Dart side against a fake host API, unit tests in XCTest and JUnit, and one integration test
per platform. List what was tried on a real device and what was not.
