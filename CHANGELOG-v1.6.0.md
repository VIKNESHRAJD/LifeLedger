# V1.6.0 — Receipt Intelligence

- Camera/gallery image capture using image_picker; interrupted capture recovery.
- Bundled ML Kit Latin-script OCR; editable suggestions for merchant, date, total, category, invoice number and payment method.
- Exact SHA-256 image matching and potential duplicate warnings.
- Encrypted receipt metadata and images in the existing vault; searchable receipt history and image view.
- Explicit attachment to existing matching expenses or creation of a new expense; no automatic posting.
- SQLite migration v4 adds optional unique receipt references, preserves previous database name and data.
- Existing workbook retains all sheets with a receipt-reference column added to Transactions.
- Eight new test cases; original test files unchanged.
- Google Drive backup and restoration reuse existing encrypted finance and vault formats with additive optional fields.

Limitations: Android compilation and 48 cumulative tests still require local validation. INR and Latin-script OCR only. No PDF OCR, GST/line-item extraction, manual image cropping, learned categories, larger vault, automatic background sync, database encryption or native Excel charts. Temporary picker files may survive interrupted sessions. Both backups must be preserved. Do not downgrade with migrated data.
