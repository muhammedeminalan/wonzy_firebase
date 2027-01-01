# References

Run `bash tool/fetch_refs.sh` once. It clones the sources below into `.refs/` at fixed
commits. `.refs/` is git-ignored and **read-only**.

## How to use them

1. Open the task's references before planning.
2. `gu_data` belongs to the owner (MIT): port and generalize freely.
3. Rival code is for understanding only. Do not copy it, even where the license allows.
   Learn the behaviour, then write our own.
4. For SDK behaviour, the resolved package source in the pub cache beats any blog post.

## Own code to port — `.refs/gu_kulupler/packages/gu_data`

| Topic | Source | Tests | Change while porting |
|---|---|---|---|
| Result | `lib/src/core/firebase_result.dart` | `test/core/firebase_result_test.dart` | Drop the imports of Auth, Storage and Remote Config errors |
| Firestore errors | `lib/src/core/firestore_error.dart` | `test/core/firestore_error_test.dart` | Drop `FirestoreRuleCode`: app rules |
| Abort in a transaction | `lib/src/core/conflict_exception.dart` | `test/core/conflict_exception_test.dart` | Carry the caller's own reason object |
| Meta fields | `lib/src/core/base_fields.dart` | `test/core/base_fields_test.dart` | Field names come from `MetaFields` |
| Soft delete | `lib/src/core/soft_delete.dart`, `lib/src/repositories/query_x.dart` | `test/core/soft_delete_test.dart` | Same |
| Service | `lib/src/services/firestore_service.dart` | `test/services/firestore_service_test.dart` | Write receipts; allow explicit hard delete |
| Document type | `lib/src/services/firestore_types.dart` | `test/services/firestore_service_test.dart` | Estimates only two fields; use the SDK option for all |
| Paging | `lib/src/core/page_cursor.dart`, `page_request.dart`, `page_result.dart` in the same folder | `test/core/page_cursor_test.dart`, `test/core/page_result_test.dart` | `hasMore` is wrong on exact multiples |
| Memory cache | `lib/src/core/read_cache.dart` | `test/core/read_cache_test.dart` | `_invalidatedAt` is never pruned: bound it |
| Write listener | `lib/src/services/firestore_write_source.dart` | `test/services/firestore_service_test.dart` | – |
| Retry | `lib/src/utils/retry_policy.dart` | `test/utils/retry_policy_test.dart` | Defaults come from `FireConfig` |
| Converters | `lib/src/utils/json_converters.dart` | `test/utils/json_converters_test.dart` | – |
| Id and parse helpers | `lib/src/repositories/repository_helpers.dart` | `test/repositories/repository_helpers_test.dart` | English messages |
| SDK stubs | `test/fakes/sdk_firestore_stubs.dart` | – | Base for our own stubs |
| Auth | `lib/src/services/auth_service.dart`, `lib/src/core/auth_error.dart` | `test/services/auth_service_test.dart` | Drop the email domain policy |
| Login lockout | `lib/src/utils/login_throttle.dart` | `test/utils/login_throttle_test.dart` | Optional, off by default |
| Storage | `lib/src/services/storage_service.dart`, `lib/src/core/storage_error.dart` | `test/services/storage_service_test.dart` | Any content type, limits from config |
| Messaging | `lib/src/services/messaging_service.dart` | `test/services/messaging_service_test.dart` | Badge channel is app-specific |

Security Rules and their tests: `.refs/gu_kulupler/firebase/firestore.rules` and
`.refs/gu_kulupler/firebase/test/rules/blocks.test.js`. The cost of keeping Rules and Dart
in step by hand: `.refs/gu_kulupler/packages/gu_data/test/repositories/rules_payload_contract_test.dart`.

## Rivals

| Look at | For |
|---|---|
| `.refs/firestore_odm/docs/adr/0002-semantics-contract-v5.md` | Mistakes they made in v1–v4 and why they changed them |
| `.refs/firestore_odm/packages/firestore_odm_builder/lib/src/model_builder_generator.dart` | Detecting annotations without `GeneratorForAnnotation` |
| `.refs/firestore_odm/packages/firestore_odm_builder/lib/src/utils/model_analyzer.dart` | Element model of analyzer 9 and later |
| `.refs/firestore_odm/packages/firestore_odm_builder/build.yaml` | Shared part builder setup |
| `.refs/firestore_odm/.github/workflows/ci.yml` | Emulator tests on a Windows runner |
| `.refs/firestoreodm-flutter/packages/cloud_firestore_odm/README.md` | The official API, for the migration guide |
| `.refs/flutterfire_gen/README.md` | Separate read, create and update types |
| `.refs/firebase_rules/firebase_rules/README.md` | Rules in Dart |

## Official documentation

| Topic | URL |
|---|---|
| Package layout | https://dart.dev/tools/pub/package-layout |
| Publishing | https://dart.dev/tools/pub/publishing |
| Automated publishing | https://dart.dev/tools/pub/automated-publishing |
| Workspaces | https://dart.dev/tools/pub/workspaces |
| pubspec | https://dart.dev/tools/pub/pubspec |
| Scoring | https://pub.dev/help/scoring |
| Effective Dart | https://dart.dev/effective-dart |
| API docs | https://dart.dev/tools/dart-doc |
| build_runner | https://dart.dev/tools/build_runner |
| source_gen | https://pub.dev/packages/source_gen |
| build_test | https://pub.dev/packages/build_test |
| cloud_firestore | https://pub.dev/documentation/cloud_firestore/latest/ |
| fake_cloud_firestore | https://pub.dev/packages/fake_cloud_firestore |
| Firestore offline behaviour | https://firebase.google.com/docs/firestore/manage-data/enable-offline |
| Firestore cursors | https://firebase.google.com/docs/firestore/query-data/query-cursors |
| Firestore limits | https://firebase.google.com/docs/firestore/quotas |
| Rules unit tests | https://firebase.google.com/docs/rules/unit-tests |
| Emulator Suite | https://firebase.google.com/docs/emulator-suite |
| Flutter plugins and Pigeon | https://docs.flutter.dev/packages-and-plugins/developing-packages |
| Conventional Commits | https://www.conventionalcommits.org/en/v1.0.0/ |
| Keep a Changelog | https://keepachangelog.com/en/1.1.0/ |
