# Third-party components

This is an inventory for license review, not a complete legal notice or certification of redistribution rights. The project currently has no verified root LICENSE. Keep every existing third-party license intact.

| Component | Use |
| --- | --- |
| Flutter, Dart, material_ui, Cupertino Icons | Application framework and widgets |
| sqflite, path, path_provider | SQLite and local file paths |
| intl | Dates and formatting |
| excel | Spreadsheet export |
| cryptography | Authenticated encryption and key derivation |
| local_auth | Device authentication |
| google_sign_in, http | Optional Google authentication and API requests |
| image_picker, google_mlkit_text_recognition | Image selection and OCR |
| Native Android OCR dependencies | Tamil/English recognition support |
| Caveat font | Optional Scholar handwriting style |
| Telegram TinyASR / dkaraush | Native offline voice engine, Apache-2.0 |
| TelegramMessenger/TinyASR model packs | Optional English/Tamil, language-identification and VAD downloads; model-card terms require release review |
| Silero VAD | Voice activity detection; MIT license |

The verified source contains the [Caveat SIL Open Font License](assets/scholar_fonts/OFL.txt). Keep that file with the font. Android OCR assets and trained-data packages require their own license review. Google services and client configuration remain subject to their applicable terms.

The native Android assets retain [TinyASR Apache-2.0](android/app/src/main/assets/tinyasr-license.txt) and [Silero MIT](android/app/src/main/assets/silero-vad-license.txt). Pinned sources and model checksums are documented in [Voice Intelligence](docs/VOICE-INTELLIGENCE.md).

Before publishing an official release, use pubspec.lock and the Gradle dependency graph to enumerate exact versions, transitive dependencies and bundled native artifacts. Review fonts, trained data, icons and branding independently. Include required license texts and attributions in the distribution.

No project-level license is chosen here. MIT or Apache-2.0 may be considered for permissive distribution after reviewing rights to the original code and compatibility of the dependencies and bundled assets.
