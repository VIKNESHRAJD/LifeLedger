# AEGIS design notes
- Apple Human Interface Guidelines: https://developer.apple.com/design/human-interface-guidelines/materials — use established materials sparingly, respect contrast and distinguish actionable controls.
- OWASP mobile application security: https://mas.owasp.org/ — distinguish authentication, storage and network controls; describe observable evidence rather than promising complete security.
- Android Storage Access Framework: https://developer.android.com/training/data-storage/shared/documents-files — user-directed documents and provider selection.
Applied: reuse AtlasGlass and theme instead of a new theme setting; group status, entry authentication and recovery; simple labels; separate verification from destructive replacement; explicit cancellation and rollback; no unverified cloud-upload status.
