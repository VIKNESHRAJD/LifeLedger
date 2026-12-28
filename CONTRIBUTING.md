# Contributing

Please start by reading the README and current roadmap. Small focused changes are easier to review than large rewrites.

The application is publicly visible while the project-level license is being reviewed. Until a license is selected, discuss proposed code redistribution or substantial patches with the maintainer.

## Working on a change

1. Check the current pubspec version and existing issue history.
2. Reproduce the problem with fictional data.
3. Create a branch from the relevant current source.
4. Keep the change scoped. Do not change schema, backup formats, signing or dependencies without explaining the impact.
5. Format changed Dart files and run `flutter analyze` and `flutter test`.
6. Add a regression test for the failure where possible.
7. Explain how you tested the change, including anything not tested.

For financial calculations, include expected integer-paise results. For backup changes, test wrong passwords, corrupted payloads and interrupted restores. For UI changes, check narrow screens, larger text, both appearances and reduced motion.

Never attach real financial, health, diary or study records, unredacted screenshots, OAuth tokens, signing information or local databases. Use the [security policy](SECURITY.md) for vulnerabilities.

Good areas to start include documentation corrections, synthetic financial tests, screen-reader labels, Tamil translation gaps and empty-state layout checks.

Please retain existing copyright notices and acknowledge third-party code or assets. Review assistance-generated changes before submitting them and disclose assistance where required. The maintainer makes release decisions after reviewing the actual changes and test evidence.
