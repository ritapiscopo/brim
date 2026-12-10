#!/bin/bash
# Brim · disinstallazione: toglie app, hook, aggiornamento automatico e dati.
set -euo pipefail
SETTINGS="$HOME/.claude/settings.json"

pkill -x Brim 2>/dev/null || true
pkill -x BrimWidget 2>/dev/null || true
rm -rf "$HOME/Applications/Brim.app"

launchctl bootout "gui/$(id -u)/local.brim.usage" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/local.brim.usage.plist"

if [ -s "$SETTINGS" ]; then
  cp "$SETTINGS" "$SETTINGS.brim-uninstall-backup-$(date +%Y%m%d-%H%M%S)"
  jq '
    def strip: map(select([.hooks[]?.command // ""] | any(test("brim/hook\\.sh")) | not));
    if .hooks then .hooks |= (with_entries(.value |= strip) | with_entries(select(.value | length > 0))) else . end
    | if (.statusLine.command // "" | test("brim/statusline")) then del(.statusLine) else . end
  ' "$SETTINGS" > "$SETTINGS.tmp" && mv "$SETTINGS.tmp" "$SETTINGS"
fi

rm -rf "$HOME/.claude/brim"
echo "Brim disinstallato. Se avevi aggiunto il widget al desktop, toglilo da \"Modifica widget…\"."
