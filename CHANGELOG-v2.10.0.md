# V2.10.0 — MOMENTS
- Daily journal with optional self-reported mood, title, highlight, gratitude, tags and one photo per date.
- Chronological memory timeline, text search, month filter, favorites and confirmed deletion.
- Seven-day mood display and calendar-day journaling streak; missing mood logs stay missing, no diagnosis or inference.
- Opt-in daily check-in at 8 PM local device time by default, adjustable; Android native inexact notifications respect system permissions and DND. Reboot and time-change rescheduling. Generic notification text, opens normal app entry.
- Existing Scholar lint fixes included. No dependency upgrades, ledger schema or signing changes. Light/dark design retained.
- Journal local app-private JSON with atomic replacement; not separately encrypted, not included in existing Drive/Relay/ledger backups. One entry per calendar day, 2 MiB/photo, 32 MiB total. No automatic cloud sync or desktop integration.
