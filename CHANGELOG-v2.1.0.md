# V2.1.0 — Advanced Security (release candidate)
- Added read-only Android privacy diagnostics and settings shortcut.
- Added main manifest cleartext-denial policy and network security XML.
- Bounded encrypted backup envelope and base64 field sizes before decoding; existing encryption format preserved.
- Added optional-device-lock reauthentication before complete restore.
- Six new policy unit tests; expected cumulative 106.
- Preserved no-vault workflow, Google Drive build helper, signing configuration and local data schemas.
- Added opt-in private key preparation helper; no signing identity migration performed.
- Full database encryption, atomic multi-database restore and device verification remain pending.
