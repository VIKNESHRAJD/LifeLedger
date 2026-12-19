#!/usr/bin/env bash
set -euo pipefail
cd "${1:-$HOME/Projects/LifeLedger}"
MODE="${2:-debug}"
[[ "$MODE" == debug || "$MODE" == release ]] || { echo 'Use debug or release.'; exit 1; }
[[ -f lib/drive_backup.dart ]] || { echo 'Not a LifeLedger project.'; exit 1; }
CONFIG="$HOME/.config/lifeledger/web-client-id"
ID="${LIFELEDGER_GOOGLE_WEB_CLIENT_ID:-}"
if [[ -z "$ID" && -f "$CONFIG" ]]; then ID="$(cat "$CONFIG")"; fi
if [[ -z "$ID" ]]; then
  printf 'Paste WEB OAuth Client ID (not Android ID or client secret): '
  IFS= read -r ID
fi
if ! [[ "$ID" =~ ^[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$ ]]; then
  echo 'Invalid client ID. Copy the Web application Client ID from Google Auth Platform. No APK was built.'; exit 1
fi
# OAuth client ID is public configuration, not a secret. Store outside repository.
(umask 077; mkdir -p "$(dirname "$CONFIG")"; printf '%s\n' "$ID" > "$CONFIG")
printf 'Building with a syntactically valid Web client ID. Google registration still needs verification.\n'
flutter build apk "--$MODE" --dart-define="LIFELEDGER_GOOGLE_WEB_CLIENT_ID=$ID"
APK="$PWD/build/app/outputs/flutter-apk/app-$MODE.apk"
[[ -f "$APK" ]] || { echo 'APK not found at expected path.'; exit 1; }
printf 'APK: %s\n' "$APK"
SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/Library/Android/sdk}}"
SIGNER=$(python3 - "$SDK" <<'PY'
from pathlib import Path
import re,sys
p=Path(sys.argv[1])/'build-tools'
files=list(p.glob('*/apksigner'))
def key(x):return tuple(int(n) for n in re.findall(r'\d+',x.parent.name))
if files:print(sorted(files,key=key)[-1])
PY
)
if [[ -n "$SIGNER" && -x "$SIGNER" ]]; then
  echo 'Actual APK signing certificate (compare SHA-1 to Android OAuth client):'
  "$SIGNER" verify --print-certs "$APK" || echo 'Certificate check failed; run signingReport and verify APK separately.'
else
  echo 'apksigner not found. Verify the actual certificate using Android SDK build-tools.'
fi
