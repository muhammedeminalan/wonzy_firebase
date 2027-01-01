# wonzy_firebase

An open source Flutter package that wraps the Firebase SDKs: typed results instead of
exceptions, soft delete, pages, writes that know about being offline, and typed collections that
are generated from your classes.

**[Read how to use it](packages/wonzy_firebase/README.md)**.

| Package | For |
|---|---|
| [`wonzy_firebase`](packages/wonzy_firebase) | Firestore, Auth, Storage, Functions, Remote Config |
| [`wonzy_firebase_generator`](packages/wonzy_firebase_generator) | Typed collections from your classes, and field lists for Security Rules |
| [`wonzy_firebase_messaging`](packages/wonzy_firebase_messaging) | Push notifications |
| [`wonzy_firebase_analytics`](packages/wonzy_firebase_analytics) | Typed events |
| [`wonzy_firebase_database`](packages/wonzy_firebase_database) | The Realtime Database |
| [`wonzy_firebase_core`](packages/wonzy_firebase_core) | The result and error types of the others. It comes with them |

> **In development.** Nothing is published on pub.dev yet.

| Version | Goal |
|---|---|
| 0.1 | Firestore runtime. Complete, not released yet |
| 0.2 | Code generation for typed collections. Complete, not released yet |
| 0.3 | Joined filters, aggregates, bulk writes, live pages, an observer for costs, limits for fields. Complete, not released yet |
| 0.4 | A command that writes the fields of your models into Security Rules, a Firestore in memory for tests, guides to move an app. Complete, not released yet |
| 0.5 | Auth: email, Google, Apple, phone, guests, a second factor, and the account. Complete, not released yet |
| 0.6 | Storage: uploads with progress and pause, downloads, lists, a policy for sizes and types. Complete, not released yet |
| 0.7 | Cloud Functions and Remote Config, packages for Messaging, Analytics and the Realtime Database, guides to App Check and Crashlytics. Complete, not released yet |
| 0.8 | The API as it is meant for 1.0, after a real app moved to the package. Complete, not released yet |
| 1.0 | After an app in production has used 0.8. See the [roadmap](docs/roadmap.md) |

The [design](docs/design.md) explains the decisions. To try the package with the Firestore
emulator, run the [example](packages/wonzy_firebase/example). The [benchmarks](docs/benchmarks.md)
compare its speed with plain `cloud_firestore`.

## Contributing

Contributions are welcome: start with [CONTRIBUTING.md](CONTRIBUTING.md). Report security
problems as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE). Not affiliated with or endorsed by Google.
