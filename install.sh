#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$HOME/.local/share/agy-usage-bar/AgyUsageBar.app"
PLIST="$HOME/Library/LaunchAgents/com.agy-usage-bar.agent.plist"
STATUSLINE="$HOME/.gemini/antigravity-cli/statusline.sh"
SETTINGS="$HOME/.gemini/antigravity-cli/settings.json"
BUNDLE_ID="com.agy-usage-bar.agent"

mkdir -p "$APP_DIR/Contents/MacOS" "$(dirname "$PLIST")" "$(dirname "$STATUSLINE")"

cat > "$APP_DIR/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key>
  <string>${BUNDLE_ID}</string>
  <key>CFBundleName</key>
  <string>AgyUsageBar</string>
  <key>CFBundleExecutable</key>
  <string>AgyUsageBar</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSUIElement</key>
  <true/>
</dict>
</plist>
EOF

echo "Compiling AgyUsageBar..."
swiftc -O -framework AppKit -framework SwiftUI "$REPO_DIR/src/main.swift" -o "$APP_DIR/Contents/MacOS/AgyUsageBar"
codesign --force --deep --sign - "$APP_DIR" >/dev/null

install -m 755 "$REPO_DIR/scripts/statusline.sh" "$STATUSLINE"

python3 - "$SETTINGS" "$STATUSLINE" <<'PY'
import json, os, sys
settings_path, cmd_path = sys.argv[1], sys.argv[2]
data = {}
if os.path.exists(settings_path):
    with open(settings_path, "r", encoding="utf-8") as f:
        data = json.load(f)
data["statusLine"] = {
    "type": "command",
    "command": cmd_path,
    "enabled": True,
    "stack_with_default": True,
}
with open(settings_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
PY

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${BUNDLE_ID}</string>
  <key>ProgramArguments</key>
  <array>
    <string>${APP_DIR}/Contents/MacOS/AgyUsageBar</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
</dict>
</plist>
EOF

if launchctl print "gui/$(id -u)/${BUNDLE_ID}" >/dev/null 2>&1; then
  launchctl bootout "gui/$(id -u)/${BUNDLE_ID}" 2>/dev/null || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    launchctl print "gui/$(id -u)/${BUNDLE_ID}" >/dev/null 2>&1 || break
    sleep 0.3
  done
fi
launchctl bootstrap "gui/$(id -u)" "$PLIST"

echo "Installed and started AgyUsageBar."
echo "Run /statusline twice (or restart agy) if the menu bar still shows '✦ --'."
