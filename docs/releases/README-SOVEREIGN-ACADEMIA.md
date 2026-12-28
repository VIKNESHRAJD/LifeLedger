# LifeLedger 2.27.0 — SOVEREIGN · ACADEMIA
Incremental Android source upgrade from 2.26.0 ORACLE. Extract outside the project.

    cd ~/Downloads
    unzip -o LifeLedger-V2.27.0-Sovereign-Academia.zip
    cd lifeledger_v2270
    bash install.sh "$HOME/Projects/LifeLedger"

Open Plan > Rhythm > Chronos > AEON > ORACLE > Academia. Search for Academia to locate Rhythm.

## Academic workspace
- Semester/subject fields, notes, syllabus, exams and assignments with due dates.
- Flashcards with SM-2-style ease and intervals; review date persists.
- Project and reference records: enter DOI, authors, links or citation manually.
- Academic dashboard (due/overdue, seven-day priority list, average marks, credit-weighted GPA and overall CGPA).
- Grade points are entered from your institution's official grading rules. Each grade record represents a course, not an individual assessment; avoid double-counting credits.
- PDF import using the existing document picker. 4 MiB total PDF limit; import stores an encrypted copy, original remains untouched. Export explicitly creates a readable copy; no embedded PDF reader.
- Chronos shortcut locks the academic workspace before opening the existing focus timer.
- Records grouped by semester and kind; no automatic extraction from PDF, OCR, automatic task rescheduling or publisher metadata lookup.

## Security
Academic workspace alone requires device authentication plus separate passphrase of at least 12 characters. Uses existing authenticated backup encryption (AES-256-GCM, PBKDF2-SHA256 600,000 iterations in the original backup format); stores only encrypted archive in app support directory. Passphrase is kept in memory while unlocked, then discarded on lock; Dart cannot guarantee physical memory zeroization. Background screen masks main workspace and relocks on return after at least one minute; manual lock available. An Android screenshot/recents protection guarantee is NOT provided, especially for dialogs. Security history is a bounded list of saved events, not a tamper-proof audit log.

Verified archive export checks decryption and validation first; restore decrypts and validates before asking to replace. Restore uses the current workspace passphrase (create a workspace with the original archive passphrase on a new device). Never forget the passphrase; there is no bypass. Backup export is manual. Keep the encrypted archive on your own storage/Drive; existing automatic backups do not include Academia. Existing global lock, vault, Aether journal and encrypted notes are unchanged. Granular locks for existing modules, diary recovery, notification masking and encrypted automatic Drive sync are not implemented here; defer to AEGIS. No external API, no dependency changes, no data migration.

## Validation / APK
    cd ~/Projects/LifeLedger
    grep '^version:' pubspec.yaml
    flutter analyze
    flutter test
    bash build_drive_apk.sh "$HOME/Projects/LifeLedger" release

Run on device and test device authentication, incorrect passphrase, background timeout, PDF picker/export, restore and themes before relying on it. Verify signing fingerprint before updating; do not uninstall. Source-only installer backup is not a phone data backup.
