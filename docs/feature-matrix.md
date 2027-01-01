# Feature matrix

Checked on 2027-01-01. Sources: package pages on pub.dev and, where marked with *, the
source at the commits pinned in `tool/fetch_refs.sh`. Refresh with the `wf-rivals` skill.

**yes** documented or in the source · **no** searched the source, not there ·
**–** not mentioned on the package page (may exist) · **part** partly

## Rivals at a glance

| Package | Version | Last activity | Approach |
|---|---|---|---|
| firestore_odm* | 5.3.0 | Dec 2026 | Full ODM with generation. Strongest rival. `cloud_firestore ^6.4.0` |
| firestore_plus | 0.1.0 | Oct–Nov 2026 | Runtime wrapper, no generation, exceptions |
| firestore_builder | 0.1.7 | Sep 2026 | Generates from a YAML file, needs Freezed |
| flutterfire_gen* | – | May 2026 | Separate read, create and update types |
| cloud_firestore_odm* | 1.0.0-dev.88 | Oct 2024 | Official pre-release, repository archived in April 2026, `cloud_firestore ^5` |
| firecraft | 0.2.0 | mid 2026 | Small CRUD wrapper |
| firebase_pagination* | 4.3.0 | Nov 2026 | Pagination widgets only, `cloud_firestore ^7.1.0` |
| firebase_rules*, firestore_access_policy | 0.2.1, 0.3.1 | 2026 | Write Rules in Dart |

## Firestore features

The last column is the version that has the feature, or is planned to have it. 0.8 is the first
version on pub.dev, and has everything up to it. 1.0 is the same API, now stable.

| Feature | firestore_odm | firestore_plus | firestore_builder | cloud_firestore_odm | wonzy target |
|---|---|---|---|---|---|
| Typed documents | yes | yes | yes | yes | 0.1 |
| Works without generation | no | yes | no | no | 0.1 |
| Typed result instead of exceptions | no | no | – | no | **0.1** |
| Normalized error codes | yes | yes | – | no | 0.1 |
| **Soft delete and restore** | no | – | – | no | **0.1** |
| **Confirmed vs queued writes** | no | – | – | no | **0.1** |
| Automatic created/updated times | no | – | – | no | 0.1 |
| Read timeout with cache fallback | no | part (timeout) | – | no | 0.1 |
| Retry with backoff | no | yes | – | no | 0.1 |
| Cursor pagination with `hasMore` | part (cursors) | yes | no | part | 0.1 |
| Transactions and batches | yes | yes | no | part (update) | 0.1 |
| Streams | yes | yes | yes | yes | 0.1 |
| Memory cache, TTL and LRU | no | yes | – | no | 0.1 |
| Typed fields, filters, ordering | yes | no | part (keys) | yes | 0.2 |
| Typed partial updates | yes | no | part | part | 0.2 |
| Nested fields | yes | no | no | no | 0.2 |
| Subcollections | yes | roadmap | yes | yes | 0.2 |
| OR and AND filters | yes | yes (native `Filter`) | – | no | 0.3 |
| `count`, `sum`, `average` | yes | part (`count`) | – | no | 0.3 |
| Value cursors, `limitToLast` | yes | yes | no | yes | 0.3 |
| Update or delete all matches | yes | – | – | no | 0.3 |
| Read source and cache policies | part (`GetOptions`) | yes (5 policies) | – | part | 0.3 |
| Request deduplication | no | yes | – | no | 0.3 |
| Logging and metrics | no | yes | – | no | 0.3 |
| **Read counter per query (cost)** | no | part (listener) | – | no | **0.3** |
| **Live pagination** | no | – | – | no | **0.3** |
| Collection group queries | part | – | – | no | 0.3 |
| Widget for a query | yes | – | – | yes | 0.3 |
| Field validators | yes (`@Min`, `@Max`) | – | – | yes | 0.3 |
| Several Firestore instances | yes | – | – | – | 0.3 |
| Native escape hatch | yes | yes | yes | yes | 0.1 |
| **Rules field lists from the model** | no | – | no | no | **0.4** |
| **Drift check in CI** | no | – | no | no | **0.4** |
| **A Firestore in memory for the typed collections** | no | no | – | no | **0.4** |
| Pluggable persistent cache | no | yes | – | no | after 1.0 |
| Migration tool from another ODM | yes | – | – | – | guide in 0.4 |
| Pipelines (Enterprise, experimental) | yes | – | – | no | after 1.0 |

`firebase_rules` and `firestore_access_policy` already generate Rules from Dart. The open
spot is narrower: keep hand-written Rules and generate only the field lists from the same
model the app uses. Do not claim to be the first Rules generator.

## Beyond Firestore

None of the packages above covers Auth and Storage next to Firestore.

| Product | In `gu_data` today | Missing | wonzy target |
|---|---|---|---|
| Auth | Email and password, verification, reset, reauthentication, claims, lockout | Google, Apple, phone, anonymous, linking, MFA, account deletion | 0.5 |
| Storage | Image upload with progress, URL, metadata | Any file type, pause and resume, delete, list, download | 0.6 |
| Functions, Analytics, Realtime Database | – | All | 0.7 |
| App Check, Crashlytics | – | All | Guides in 0.7, no wrapper |
| Remote Config | App-specific getters | Typed generic access | 0.7 |
| Messaging | Token, open events, iOS badge | Topics, permission, image notifications | 0.7. Badges, images and channels are guides or left to the app |
