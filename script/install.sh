#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$ROOT_DIR/script/build.sh"
DESTINATION="$HOME/Applications/ato?.app"
if [[ -e "$DESTINATION" ]]; then
  test "$(plutil -extract CFBundleIdentifier raw "$DESTINATION/Contents/Info.plist")" = "work.hayashigoto.UsageRings"
  python3 - "$DESTINATION/Contents/Info.plist" "$ROOT_DIR/dist/ato?.app/Contents/Info.plist" <<'PY'
from pathlib import Path
import plistlib
import re
import sys

def version(path):
    metadata = plistlib.loads(Path(path).read_bytes())
    if not isinstance(metadata, dict):
        raise ValueError()
    release = metadata.get("CFBundleShortVersionString", "")
    build = str(metadata.get("CFBundleVersion", ""))
    if not isinstance(release, str) or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", release) or not re.fullmatch(r"[1-9][0-9]*", build):
        raise ValueError()
    return tuple(map(int, release.split("."))), int(build)

try:
    installed, incoming = map(version, sys.argv[1:])
except (OSError, ValueError, plistlib.InvalidFileException):
    raise SystemExit("Cannot compare app versions; nothing changed.")
if incoming[0] < installed[0]:
    raise SystemExit("The new app version must not be older than the installed version; nothing changed.")
# Sparkle and WidgetKit use build numbers to distinguish updates.
if incoming[1] <= installed[1]:
    raise SystemExit("The new app build must be greater than the installed build; nothing changed.")
PY
fi
APPLICATIONS_DIR="$(dirname "$DESTINATION")"
mkdir -p "$APPLICATIONS_DIR"
INSTALL_WORK_DIR="$(mktemp -d "$APPLICATIONS_DIR/.usage-rings-XXXXXX")"
trap 'rm -rf "$INSTALL_WORK_DIR"' EXIT
STAGED_APP="$INSTALL_WORK_DIR/ato?.app"
ditto "$ROOT_DIR/dist/ato?.app" "$STAGED_APP"
codesign --verify --deep --strict "$STAGED_APP"
CLAUDE_SETUP=("$ROOT_DIR/script/claude-statusline-setup.py" --helper "$DESTINATION/Contents/Helpers/UsageRingsStatusline" --skip-existing)
python3 "${CLAUDE_SETUP[@]}" --check
# Match the literal question mark and the executable shipped through 0.5.3.
pkill -u "$UID" -x '(UsageRings|ato[?])' >/dev/null 2>&1 || true
rm -rf "$DESTINATION"
mv "$STAGED_APP" "$DESTINATION"
CLAUDE_SETUP_STATUS=0
python3 "${CLAUDE_SETUP[@]}" || CLAUDE_SETUP_STATUS=$?
/usr/bin/open "$DESTINATION" --args -SUEnableAutomaticChecks NO
echo "Installed: $DESTINATION"
if [[ "$CLAUDE_SETUP_STATUS" != 0 ]]; then
  echo "ato? opened, but its Claude status line could not be configured." >&2
fi
exit "$CLAUDE_SETUP_STATUS"
