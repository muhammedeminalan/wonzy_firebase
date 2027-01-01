# 0001 — One runtime package with several entry points

**Status:** Accepted (owner, 2027-01-01)

**Context.** The package covers several Firebase products. Separate packages would give
users only the plugins they need, at the cost of several versions, changelogs and releases
for a single maintainer.

**Decision.** One runtime package, `wonzy_firebase`, with one entry point per product.
Modules depend only on `src/core`, never on each other.

**Consequences.**
- Separate imports do not separate dependencies. An app that only needs Firestore still
  installs the Auth and Storage plugins once those modules ship. The README says so.
- The module boundary keeps a later split possible; `wonzy_firebase` could then re-export
  the new packages.
- Messaging, Analytics and Crashlytics need extra native setup. Whether they join this
  package is decided in `WF-90`, not assumed.
