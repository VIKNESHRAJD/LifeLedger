# LifeLedger V2.21.1 — PRISM Hotfix
Run on either 2.20.0 (full Prism upgrade) or 2.21.0 (in-place correction). A retry on 2.21.1 revalidates without increasing version. No new dependency, device database changes or signing changes. The installer backs up source, applies checked patches, formats, analyzes and runs tests. It stops on errors. Keep phone backups separately; do not uninstall the app.

    cd ~/Downloads
    unzip -o LifeLedger-V2.21.1-Prism-Hotfix.zip
    cd lifeledger_v2211
    bash install.sh "$HOME/Projects/LifeLedger"

Expected version for Aether +35 or Prism +36: 2.21.1+37.

The fixes address malformed Dart conditional opacity expressions and the current Flutter reorder API. Existing dashboard controls, glass materials, themes, typography and preferences are retained.

## Next version: Selene Elite
The original 2.22.0 installer accepts only 2.21.0. After PRISM passes, extract Selene Elite and run the included helper once to accept 2.21.1 without weakening other source checks:

    python3 "$HOME/Downloads/lifeledger_v2211/prepare_selene.py" "$HOME/Downloads/lifeledger_v2220"
    cd "$HOME/Downloads/lifeledger_v2220"
    bash install.sh "$HOME/Projects/LifeLedger"

The helper backs up the original Selene patch and changes only its version check. Selene itself still needs source and Flutter validation.

## Verification
Installer patches are tested on copies of the diagnostic source and generated Prism source. The available diagnostics did not include the full Flutter project and SDK, so compilation, tests and APK build must be run on the Mac. Do not build or distribute an APK until analysis and tests pass.
