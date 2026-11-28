#!/usr/bin/env bash
set -euo pipefail

BUNDLE_ID="com.agy-usage-bar.agent"
PLIST="$HOME/Library/LaunchAgents/${BUNDLE_ID}.plist"
APP_DIR="$HOME/.local/share/agy-usage-bar"

launchctl bootout "gui/$(id -u)/${BUNDLE_ID}" 2>/dev/null || true
rm -f "$PLIST"
rm -rf "$APP_DIR"

echo "Uninstalled AgyUsageBar. (~/.gemini/antigravity-cli/settings.json was left untouched.)"
