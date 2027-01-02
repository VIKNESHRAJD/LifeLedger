# Voice Intelligence — 2.37.0+54 development

## Scope and use

Open Money or Settings → Voice Intelligence. Choose English, Tamil or Auto, confirm a model download, then tap Record. Stop to transcribe (maximum 30 seconds). After reviewing and editing the transcript, choose Review as ledger entry. The existing ledger editor requires explicit confirmation and the ordinary amount/date/account validation. Copy transcript is also available with clipboard disclosure.

The engine is local, not a Telegram account integration. Internet is required only for the user-initiated model download in this feature, not transcription. The feature does not stream audio, post transactions automatically, or record in the background. It works only in an Android ARM64 build with the native engine. Other targets keep manual text entry and display that audio capture is unavailable. Automatic language selection chooses one language per recording, and is not reliable for Tanglish/code-switching. No spoken number words are guessed by the parser; review every amount and direction. Explicit numeric suggestions with ambiguous multiple numbers are omitted. No ledger schema changes.

## Sources and integrity

- [TinyASR engine](https://github.com/dkaraush/tinyasr/tree/82df8aaa266baacd80f54f80459028dd24e55b31), revision `82df8aaa266baacd80f54f80459028dd24e55b31`, API 10, Apache-2.0.
- [Telegram model pack](https://huggingface.co/TelegramMessenger/TinyASR/tree/444b8ff30da9237f4b0e9532bf483d158dde40cb/models), revision `444b8ff30da9237f4b0e9532bf483d158dde40cb`.
- [Silero VAD](https://github.com/snakers4/silero-vad) is MIT licensed; see the bundled license asset.

| Gzip pack | SHA-256 |
| --- | --- |
| en-ru-uk.tzf.gz | 5215d4e6c90b9c119f1267862d83833ba5b6ea9c28c5df4ebefe4265e26f2f53 |
| ta-te-kn-ml.tzf.gz | 650a602c38c3472f0edc7aed79419fa059dc1b8887dc2e49e2333503add04853 |
| silero_vad.onnx.gz | 4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13 |
| tinylid.bin.gz | 40237963d6012b31ac8a62a3efe887f0a1a1a07ed6dd99bf0b3e48b739029876 |

No model weights are bundled in the APK. English/Tamil are approximately 34/39 MB including common VAD; both plus automatic identification about 78 MB. Actual disk use is larger while decompressing, and latency and model memory need device measurement. Downloads are HTTPS, bounded and checksum verified before replacement; integrity is checked again before inference. Models live in app-private no-backup storage, and temporary decompressed model files are removed after inference. Audio is held in memory, not deliberately written to a file. There is no promise of forensic memory erasure. Full licensing and native dependency review must precede publication.

## Build on macOS

Use an installed stable Rust toolchain (rustup, edition 2024) and Android NDK r28 or later from Android Studio SDK Manager. If using a non-default NDK path, set LIFELEDGER_NDK to its installed directory. The build script fetches the pinned source, verifies headers, and compiles for aarch64-linux-android24; it does not download speech models. Native source retrieval and rustup require network unless locally cached. The normal Flutter dependencies and signing configuration are unchanged.

```bash
rustup --version
python3 scripts/build_tinyasr.py
python3 scripts/test_voice_release.py
```

Use scripts/release_candidate.py build with the existing external keystore, approved certificate fingerprint, and Android tools. It builds the native library before prompting for private signing passwords, builds the release APK, verifies the signing identity, manifest/version, and ARM64 library in the APK. A native structure check verifies packaging, not runtime behavior; compile/link, JNI, microphone compatibility, accuracy, latency and actual 16KB Android loading must still be tested. Debug CI without a native engine intentionally does not claim voice recognition. Do not install a differently signed APK or bypass the UAT gate.
