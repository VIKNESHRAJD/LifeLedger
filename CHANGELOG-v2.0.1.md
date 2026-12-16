# V2.0.1 — Stability & Drive connection repair
- Separate account selection, permission and verified Drive API state.
- Reuse initial authorization token; allow interactive retry; clear cached rejected token on HTTP 401, never replay writes automatically.
- Wait briefly for Android resume after account/consent UI.
- Display sanitized plugin error code and actionable API error class; tolerate empty Drive history.
- Validate compiled OAuth client ID and supply reusable build helper outside Git configuration.
- Preserve no-vault workflow, legacy archive recovery, existing Drive scope, all databases, package ID, signing and dependencies.
- Eight additional regression tests. No Flutter compilation or hardware testing performed in authoring environment.
