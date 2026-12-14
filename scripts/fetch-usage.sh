#!/bin/bash
# Legge i limiti d'uso dal server Anthropic (come il menu dell'app Claude) e aggiorna usage.json.
# Usa il token OAuth di Claude Code dal Portachiavi, in sola lettura: non lo rinnova mai,
# così non interferisce con il login di Claude Code. Token scaduto → salta, il widget mostra il dato vecchio.
export PATH="/usr/bin:/bin:/usr/sbin:/sbin"
dir="$HOME/.claude/brim"
log="$dir/fetch.log"
mkdir -p "$dir"
fail() { echo "$(date '+%d/%m %H:%M:%S') $*" > "$log"; exit 0; }

creds=$(security find-generic-password -s "Claude Code-credentials" -w 2>/dev/null) || fail "credenziali non trovate nel Portachiavi"
exp=$(jq -r '.claudeAiOauth.expiresAt // 0' <<<"$creds")
# Token in scadenza (meno di 10 min): fa rinnovare il login a Claude Code stesso, senza consumare
# limiti. `claude auth status` non basta; `claude mcp list` sì (contatta i server MCP di claude.ai).
# Serve a chi usa solo l'app desktop, che ha un login suo e non aggiorna questo token.
# Al massimo un tentativo ogni 30 minuti.
if [ "$(( exp / 1000 - 600 ))" -le "$(date +%s)" ]; then
  mark="$dir/.last-auth-check"
  if [ -z "$(find "$mark" -mmin -30 2>/dev/null)" ]; then
    touch "$mark"
    cl=$(command -v claude || ls "$HOME/.local/bin/claude" /opt/homebrew/bin/claude /usr/local/bin/claude 2>/dev/null | head -1)
    [ -n "$cl" ] && (cd "$HOME" && "$cl" mcp list >/dev/null 2>&1)
    creds=$(security find-generic-password -s "Claude Code-credentials" -w 2>/dev/null)
    new=$(jq -r '.claudeAiOauth.expiresAt // 0' <<<"$creds")
    if [ "$new" != "$exp" ]; then
      echo "$(date '+%d/%m %H:%M:%S') token rinnovato con claude mcp list" >> "$dir/fetch-auth.log"
    else
      echo "$(date '+%d/%m %H:%M:%S') claude mcp list non ha rinnovato il token" >> "$dir/fetch-auth.log"
    fi
    exp=$new
  fi
fi
[ "$(( exp / 1000 ))" -gt "$(date +%s)" ] || fail "token scaduto: si rinnova alla prossima sessione di Claude Code"

tmp="$dir/usage.api.tmp.$$"
code=$(jq -r '"Authorization: Bearer \(.claudeAiOauth.accessToken)\nanthropic-beta: oauth-2025-04-20\nAccept: application/json"' <<<"$creds" |
  curl -sS -m 15 -o "$tmp" -w '%{http_code}' -H @- https://api.anthropic.com/api/oauth/usage 2>/dev/null)
unset creds
[ "$code" = "200" ] || { rm -f "$tmp"; fail "HTTP $code"; }

jq --argjson now "$(date +%s)" '
  def ts: if type=="string" then (try (sub("\\.[0-9]+";"") | sub("\\+00:00$";"Z") | fromdateiso8601) catch null) else . end;
  def win: if . == null then null
           else {used_percentage: (.utilization_precise // .utilization), resets_at: (.resets_at | ts)} end;
  {updated_at: $now, source: "api", five_hour: (.five_hour | win), seven_day: (.seven_day | win)}' "$tmp" > "$tmp.out" \
  && mv "$tmp.out" "$dir/usage.json" && rm -f "$tmp" "$log" || { rm -f "$tmp" "$tmp.out"; fail "risposta non valida"; }
