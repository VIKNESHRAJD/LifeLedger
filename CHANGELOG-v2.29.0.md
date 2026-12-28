# 2.29.0 — CONTINUUM
- Reworked Relay into a streamlined device exchange center, preserving full checkpoint compatibility.
- Added encrypted change-only revision files with exact parent/target fingerprint verification and duplicate-aware record differences.
- Added three-way comparison against the shared checkpoint for independent collection changes; overlapping changes are blocked.
- Added guarded export baseline recording and explicit safety backup before replacement.
- Added separate desktop companion generator for macOS, Windows and Linux with native picker, local SQLite, basic transactions and light/dark modes.
- Nine new regression tests; no Android dependency or database changes.
- Deferred background Drive synchronization, full desktop parity and general record-level conflict resolution.
