#!/bin/bash
# Brim · installazione
#   ./install.sh           installa scaricando l'app già pronta (non serve Xcode)
#   ./install.sh --build   compila l'app da qui (serve Xcode + XcodeGen)
set -euo pipefail
cd "$(dirname "$0")"

REPO="ritapiscopo/brim"
DIR="$HOME/.claude/brim"
SETTINGS="$HOME/.claude/settings.json"
AGENT="$HOME/Library/LaunchAgents/local.brim.usage.plist"
APP="$HOME/Applications/Brim.app"

bold() { printf '\033[1m%s\033[0m\n' "$*"; }
ok()   { printf '  \033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }
die()  { printf '  \033[31m✗\033[0m %s\n' "$*"; exit 1; }

bold "Brim · installazione"

# 1. requisiti ---------------------------------------------------------------
ver=$(sw_vers -productVersion)
[ "$(printf '%s\n14.4\n' "$ver" | sort -V | head -1)" = "14.4" ] || die "Serve macOS 14.4 o più recente (hai $ver)."
if ! command -v jq >/dev/null; then
  command -v brew >/dev/null || die "Serve jq: installa Homebrew (https://brew.sh) e rilancia."
  brew install jq >/dev/null && ok "installato jq"
fi
security find-generic-password -s "Claude Code-credentials" >/dev/null 2>&1 \
  || warn "Non trovo il login di Claude Code: apri 'claude' e fai il login, altrimenti i limiti non si aggiornano."

# 2. script -----------------------------------------------------------------
mkdir -p "$DIR"
cp scripts/hook.sh scripts/statusline.sh scripts/fetch-usage.sh "$DIR/"
chmod +x "$DIR"/*.sh
ok "script copiati in ~/.claude/brim"

# 3. hook di Claude Code (impostazioni utente, con backup) -------------------
mkdir -p "$(dirname "$SETTINGS")"
[ -s "$SETTINGS" ] || echo '{}' > "$SETTINGS"
backup="$SETTINGS.brim-backup-$(date +%Y%m%d-%H%M%S)"
cp "$SETTINGS" "$backup"
H="~/.claude/brim/hook.sh"
jq --arg h "$H" --arg sl "~/.claude/brim/statusline.sh" '
  def cmd($c): {hooks: [{type: "command", command: $c}]};
  # toglie eventuali hook di Brim già presenti (reinstallazione), lascia stare tutti gli altri
  def strip: map(select([.hooks[]?.command // ""] | any(test("brim/hook\\.sh")) | not));
  def put($ev; $groups): .hooks[$ev] = (((.hooks[$ev] // []) | strip) + $groups);
  .hooks //= {}
  | put("UserPromptSubmit"; [cmd("\($h) working")])
  | put("PostToolUse";      [cmd("\($h) working")])
  | put("Notification";     [cmd("\($h) waiting") + {matcher: "permission_prompt"},
                             cmd("\($h) idle")    + {matcher: "idle_prompt"}])
  | put("Stop";             [cmd("\($h) done")])
  | put("StopFailure";      [cmd("\($h) done")])
  | put("Interrupt";        [cmd("\($h) done")])
  | put("SessionEnd";       [cmd("\($h) end")])
  # statusline: solo se non ne hai già una tua
  | if .statusLine == null then .statusLine = {type: "command", command: $sl, padding: 0} else . end
' "$backup" > "$SETTINGS.tmp" && mv "$SETTINGS.tmp" "$SETTINGS"
ok "hook aggiunti a ~/.claude/settings.json (backup: $(basename "$backup"))"
jq -e '.statusLine.command | test("brim/statusline")' "$SETTINGS" >/dev/null 2>&1 \
  || warn "Hai già una statusline tua: la lascio com'è (Brim prende i limiti anche senza)."

# 4. aggiornamento dei limiti ogni 2 minuti ----------------------------------
mkdir -p "$(dirname "$AGENT")"
cat > "$AGENT" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>local.brim.usage</string>
  <key>ProgramArguments</key><array><string>$DIR/fetch-usage.sh</string></array>
  <key>StartInterval</key><integer>120</integer>
  <key>RunAtLoad</key><true/>
  <key>ProcessType</key><string>Background</string>
</dict>
</plist>
EOF
launchctl bootout "gui/$(id -u)/local.brim.usage" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$AGENT"
ok "aggiornamento dei limiti attivo (ogni 2 minuti)"

# 5. app ----------------------------------------------------------------------
if [ "${1:-}" = "--build" ]; then
  app/build.sh >/dev/null
  ok "app compilata e installata in ~/Applications"
else
  tmp=$(mktemp -d)
  curl -fsSL "https://github.com/$REPO/releases/latest/download/Brim.zip" -o "$tmp/Brim.zip" \
    || die "Download dell'app non riuscito. Se hai Xcode: ./install.sh --build"
  pkill -x Brim 2>/dev/null || true
  pkill -x BrimWidget 2>/dev/null || true
  mkdir -p "$HOME/Applications"
  rm -rf "$APP"
  ditto -x -k "$tmp/Brim.zip" "$HOME/Applications/"
  rm -rf "$tmp"
  open "$APP"
  ok "app installata in ~/Applications"
fi

echo
bold "Fatto! Ultimi due passi, a mano:"
echo "  1. Widget: clic destro sul desktop → Modifica widget… → cerca \"Brim\" e trascinalo sul desktop."
echo "  2. Nel menu di Brim (barra in alto) attiva \"Apri all'avvio del Mac\"."
echo
echo "Le conversazioni già aperte compaiono dal loro prossimo messaggio."
