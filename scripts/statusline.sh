#!/bin/sh
set -eu
mkdir -p "$HOME/.cache"
tmp="$HOME/.cache/agy-usage.json.tmp.$$"
cat > "$tmp"
mv "$tmp" "$HOME/.cache/agy-usage.json"
