# Security

LifeLedger stores financial and personal records. If you find a security issue, please do not include account details, real transactions, diary content, health records, keys or recovery phrases in a public issue.

Use GitHub's private vulnerability reporting option on the repository's Security tab if available. If it is unavailable, ask the maintainer for a private contact route using the [GitHub profile](https://github.com/VIKNESHRAJD). Share a minimal reproduction with fictional data, the source version, device and expected behaviour. Do not publish sensitive details before a fix has been evaluated.

## Current security scope

- Use the latest source that has been validated on your device. There is no formal supported-version or security patch schedule yet.
- Backup encryption and local authentication are separate mechanisms. They do not establish universal encryption at rest or guarantee that every cross-module route is protected.
- Use a strong unique backup passphrase. Keep a separate backup and verify restoration on test data.
- APK updates require compatible package and signing identities. The inspected Android baseline uses debug signing even for its release build configuration. Production signing and distribution need independent review.
- Keep OAuth secrets, tokens, signing keys, recovery files and personal databases outside version control.

The project has not received an independent security audit. See [privacy](PRIVACY.md) and [known limitations](docs/KNOWN_LIMITATIONS.md).
