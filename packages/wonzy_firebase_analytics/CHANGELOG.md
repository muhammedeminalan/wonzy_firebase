# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## 1.0.0 (2027-01-02)

The API is stable: a breaking change needs version 2.0.0. The code is the same as in 0.2.0.

The comment of `AnalyticsEvent` says to extend it and not to implement it, because a minor version
can add members.

## 0.2.0 (2027-01-02)

### Changed

- The package depends on `wonzy_firebase_core` 1.0.0.

## 0.1.1 (2027-01-02)

### Added

- The documentation in Turkish: `README.tr.md`, and a short part in the README. The code is the
  same as in 0.1.0.
- The README has every call with its limits, and the rules for names and values.

## 0.1.0 (2027-01-01)

### Added

- `WonzyAnalytics`: events, screen views, the user id, user properties, consent, and the switch for
  collection. Nothing throws: a failure is an `AnalyticsError`.
- `AnalyticsEvent`: an event of the app, declared once as a constant or a class.
- Names, parameters and values are checked before they are sent. What no platform and no plan of
  Analytics accepts is a failure, and `onUnexpectedError` hears about it. A debug build also warns
  about what Analytics leaves out without Analytics 360, and about a `purchase` without a currency.
