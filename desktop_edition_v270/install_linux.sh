#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ "$(uname -s)" == Linux ]] || { echo 'Linux only.'; exit 1; }
BUNDLE="$PWD/build/linux/x64/release/bundle"
[[ -x "$BUNDLE/lifeledger_desktop" && -d "$BUNDLE/lib" && -d "$BUNDLE/data" ]] || { echo 'Build the Linux release first: flutter build linux --release'; exit 1; }
DEST="$HOME/.local/opt/lifeledger-desktop/2.7.0"
LAUNCHER="$HOME/.local/share/applications/lifeledger-relay.desktop"
[[ ! -e "$DEST" && ! -e "$LAUNCHER" ]] || { echo 'Existing install or launcher found; no files overwritten.'; exit 1; }
mkdir -p "$(dirname "$DEST")" "$(dirname "$LAUNCHER")"
cp -a "$BUNDLE" "$DEST"
cat > "$DEST/lifeledger.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect width="100" height="100" rx="22" fill="#000"/><path d="M25 20V79H79M43 20V60H79" stroke="#f5f5f7" stroke-width="6" stroke-linecap="round" stroke-linejoin="round" fill="none"/><circle cx="74" cy="28" r="6" fill="#a8c7ff"/></svg>
SVG
python3 - "$DEST" "$LAUNCHER" <<'PY'
import sys
from pathlib import Path
folder,launcher=map(Path,sys.argv[1:])
def quoted(s):
    return '"'+str(s).replace('\\','\\\\').replace('"','\\"').replace('`','\\`').replace('$','\\$').replace('%','%%')+'"'
launcher.write_text('[Desktop Entry]\nType=Application\nName=LifeLedger Relay\nComment=Private personal finance and organisation\nExec='+quoted(folder/'lifeledger_desktop')+'\nIcon='+str(folder/'lifeledger.svg')+'\nTerminal=false\nCategories=Office;Finance;\n')
PY
printf 'Installed: %s\nOpen LifeLedger Desktop from your application menu. Existing data directory was not modified.\n' "$DEST"
