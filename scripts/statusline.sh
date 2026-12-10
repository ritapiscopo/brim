#!/bin/bash
# Statusline di Claude Code: mostra modello · cartella · branch · limiti
# e salva rate_limits in ~/.claude/brim/usage.json per Brim.
input=$(cat)
dir="$HOME/.claude/brim"
mkdir -p "$dir"

# Normalizza resets_at (epoch s/ms o stringa ISO) in epoch secondi.
JQ_DEFS='def ts: if type=="number" then (if . > 1e12 then ./1000 else . end | floor)
  elif type=="string" then (try (sub("\\.[0-9]+";"") | sub("\\+00:00$";"Z") | fromdateiso8601) catch null)
  else null end;
def win: if . == null then null else {used_percentage: .used_percentage, resets_at: (.resets_at | ts)} end;'

# Salva i limiti solo se presenti (compaiono dopo la prima risposta, per abbonamenti Pro/Max).
if jq -e '.rate_limits.five_hour or .rate_limits.seven_day' >/dev/null 2>&1 <<<"$input"; then
  tmp="$dir/usage.json.tmp.$$"
  jq --argjson now "$(date +%s)" "$JQ_DEFS"'
    { updated_at: $now,
      five_hour: (.rate_limits.five_hour | win),
      seven_day: (.rate_limits.seven_day | win) }' <<<"$input" > "$tmp" && mv "$tmp" "$dir/usage.json"
fi

# Riga di stato
model=$(jq -r '.model.display_name // "Claude"' <<<"$input")
cwd=$(jq -r '.workspace.current_dir // .cwd // empty' <<<"$input")
[ -z "$cwd" ] && cwd="$PWD"
branch=$(git -C "$cwd" --no-optional-locks branch --show-current 2>/dev/null)

pct() { # $1 = percentuale -> colorata
  jq -rn --argjson p "${1:-null}" '
    if $p == null then "–" else
      ($p|round) as $r |
      if $p >= 85 then "\u001b[31m\($r)%\u001b[0m"
      elif $p >= 75 then "\u001b[38;5;208m\($r)%\u001b[0m"
      else "\($r)%" end end'
}
five=$(jq -r '.rate_limits.five_hour.used_percentage // "null"' <<<"$input")
week=$(jq -r '.rate_limits.seven_day.used_percentage // "null"' <<<"$input")

line="\033[36m${model}\033[0m · ${cwd##*/}"
[ -n "$branch" ] && line+=" \033[35m(${branch})\033[0m"
if [ "$five" != "null" ] || [ "$week" != "null" ]; then
  line+=" · 5h $(pct "$five") · 7d $(pct "$week")"
fi
printf '%b\n' "$line"
