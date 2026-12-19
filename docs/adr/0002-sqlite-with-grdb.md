# 2. SQLite through GRDB for storage

Decided December 18, 2026.

## Context

v0.1 saves every set the moment it is logged, works offline, and needs a backup
that can be restored, because free installs make deleting the app risky. The
project also means to show its database work: a normalized schema with foreign
keys, indexes on the paths queries take, transactions and versioned migrations,
documented in `docs/SCHEMA.md`.

## Decision

- **SQLite, through the GRDB library**, in its own `Packages/Persistence`.
- **Tables and migrations written by hand in SQL**, one numbered migration per
  change, never edited once shipped.
- **Only `Persistence` talks to the database.** Screens get plain values, and
  live updates when data changes.
- **A backup is a consistent copy of the database file.**

## Alternatives

- **SwiftData:** Apple's own and the least code, but it lays out the tables
  itself, hides the SQL and gives less control over migrations. A backup would
  be hard to read outside the app.
- **SQLiteData:** a newer, SwiftData-style layer built on GRDB. Pleasant to use
  in views, but it brings several more packages and Swift macros that add build
  time on the Mac, and its queries sit in views, past the `Persistence`
  boundary. It works on the same database and migrations, so it can be added
  later.
- **Core Data:** older, with the same hidden layout as SwiftData.
- **SQLite's C interface directly:** no dependency, but a lot of unsafe glue code
  for what GRDB already does well.

## Consequences

- One third-party runtime dependency, pinned in `Package.resolved` and updated by
  hand after reading its changes.
- `Persistence` builds on Apple's SQLite, so its tests run on the Mac and in a
  macOS CI job, not on Windows.
- A backup opens in Python with `sqlite3` and pandas.
