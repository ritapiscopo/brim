#!/bin/bash
# Dati finti per gli screenshot: Brim li mostra al posto di quelli veri (che restano intatti).
#   tools/demo.sh            scena normale: sessione arancione, settimana verde, 5 conversazioni
#   tools/demo.sh rosso      limiti quasi finiti
#   tools/demo.sh zero       finestra delle 5 ore appena azzerata
#   tools/demo.sh off        torna ai dati veri
set -euo pipefail
dir="$HOME/.claude/brim"
mkdir -p "$dir"

if [ "${1:-}" = "off" ]; then
  rm -f "$dir/demo-usage.json" "$dir/demo-sessions.json"
  echo "Modo prova spento: Brim mostra di nuovo i dati veri."
  exit 0
fi

case "${1:-normale}" in
  rosso) five='{"used_percentage": 93, "resets_in": 1500}'; week='{"used_percentage": 88, "resets_in": 129600}' ;;
  zero)  five='null';                                       week='{"used_percentage": 41, "resets_in": 302400}' ;;
  *)     five='{"used_percentage": 78, "resets_in": 6480}'; week='{"used_percentage": 41, "resets_in": 302400}' ;;
esac

# tempi relativi: resets_in = secondi al ripristino, ago = secondi dall'ultima attività
cat > "$dir/demo-usage.json" <<EOF
{ "updated_ago": 40, "five_hour": $five, "seven_day": $week }
EOF
cat > "$dir/demo-sessions.json" <<'EOF'
{
  "demo-1": { "project": "sito-pasticceria",  "path": "/tmp", "state": "waiting", "ago": 95,   "term": "Apple_Terminal", "entry": "cli" },
  "demo-2": { "project": "tesi-magistrale",   "path": "/tmp", "state": "working", "ago": 20,   "entry": "claude-desktop", "title": "Revisione del capitolo 3" },
  "demo-3": { "project": "bot-telegram",      "path": "/tmp", "state": "working", "ago": 240,  "term": "Apple_Terminal", "entry": "cli" },
  "demo-4": { "project": "report-vendite",    "path": "/tmp", "state": "done",    "ago": 1260, "entry": "claude-desktop", "title": "Grafici del trimestre" },
  "demo-5": { "project": "dotfiles",          "path": "/tmp", "state": "done",    "ago": 5400, "term": "Apple_Terminal", "entry": "cli" }
}
EOF
echo "Modo prova acceso (${1:-normale}). Per tornare ai dati veri: tools/demo.sh off"
