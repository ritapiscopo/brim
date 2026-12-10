#!/bin/bash
# Brim · hook di Claude Code: registra lo stato delle conversazioni in ~/.claude/brim/
#   sessions.json → per conversazione (session_id): lo legge l'app Brim
#   state.json    → per progetto (cartella): serve al percorso veloce
# Uso: hook.sh <working|waiting|idle|done|end>
#   end = SessionEnd: rimuove progetto e conversazione
state="${1:?stato mancante}"
dir="$HOME/.claude/brim"
cache="$dir/.cur"   # stato corrente per progetto e per conversazione: serve al percorso veloce

input=$(cat)        # letto sempre; jq solo se serve (può essere grande dopo un tool)

# Chiave progetto = cartella del progetto (variabile d'ambiente dei hook), altrimenti cwd.
key="$CLAUDE_PROJECT_DIR"
if [ -z "$key" ]; then
  key=$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null)
  [ -z "$key" ] && key="$PWD"
fi
# session_id con una regex di bash (è tra i primi campi): niente jq sul percorso veloce.
sid=""
[[ ${input:0:2000} =~ \"session_id\"[[:space:]]*:[[:space:]]*\"([A-Za-z0-9_-]+)\" ]] && sid="${BASH_REMATCH[1]}"

pfile="$cache/${key//\//%2F}"
sfile="$cache/s_${sid:-none}"
pcur=""; scur=""
[ -f "$pfile" ] && read -r pcur < "$pfile"
[ -f "$sfile" ] && read -r scur < "$sfile"

# idle_prompt ("Claude aspetta il tuo messaggio", ~60 s dopo la fine): non trasforma ✅ in 🔔.
if [ "$state" = "idle" ]; then
  [ "${scur:-$pcur}" = "done" ] && exit 0
  state="waiting"
fi

# Percorso veloce (PostToolUse gira dopo ogni tool): già "working" ovunque → niente da fare.
if [ "$state" = "working" ] && [ "$pcur" = "working" ] && { [ -z "$sid" ] || [ "$scur" = "working" ]; }; then
  exit 0
fi

mkdir -p "$cache"
f="$dir/state.json"
sf="$dir/sessions.json"
now=$(date +%s)

# Lock semplice: più sessioni possono scrivere insieme.
lock="$dir/.state.lock"
for _ in $(seq 40); do mkdir "$lock" 2>/dev/null && break; sleep 0.05; done
trap 'rmdir "$lock" 2>/dev/null' EXIT

jq -e 'type == "object"' "$f" >/dev/null 2>&1 || echo '{}' > "$f"
jq -e 'type == "object"' "$sf" >/dev/null 2>&1 || echo '{}' > "$sf"

if [ "$state" = "end" ]; then
  jq --arg k "$key" 'del(.[$k])' "$f" > "$f.tmp.$$" && mv "$f.tmp.$$" "$f"
  [ -n "$sid" ] && jq --arg s "$sid" 'del(.[$s])' "$sf" > "$sf.tmp.$$" && mv "$sf.tmp.$$" "$sf"
  rm -f "$pfile" "$sfile"
  exit 0
fi

# Dove gira la sessione, per "portami lì": tty del terminale e pid del processo claude
# (il pid serve all'app per accorgersi di un terminale chiuso, quando SessionEnd non arriva).
tty=""; cpid=0; pid=$PPID
for _ in 1 2 3 4 5 6 7 8; do
  { [ -z "$pid" ] || [ "$pid" -le 1 ]; } && break
  read -r ppid t comm <<<"$(ps -o ppid=,tty=,comm= -p "$pid" 2>/dev/null)"
  [ "$cpid" = 0 ] && [ "${comm##*/}" = "claude" ] && cpid=$pid
  [ -z "$tty" ] && [ -n "$t" ] && [ "$t" != "??" ] && tty="/dev/$t"
  [ "$cpid" != 0 ] && [ -n "$tty" ] && break
  pid=$ppid
done

args=(--arg k "$key" --arg p "${key##*/}" --arg s "$state" --argjson t "$now" --arg sid "$sid"
      --arg term "${TERM_PROGRAM:-}" --arg tty "$tty" --arg entry "${CLAUDE_CODE_ENTRYPOINT:-}"
      --argjson cpid "$cpid")
jq "${args[@]}" \
  '.[$k] = {project: $p, state: $s, updated_at: $t, term: $term, tty: $tty, entry: $entry, session_id: $sid}' \
  "$f" > "$f.tmp.$$" && mv "$f.tmp.$$" "$f"
if [ -n "$sid" ]; then
  jq "${args[@]}" \
    '.[$sid] = ((.[$sid] // {started_at: $t}) + {session_id: $sid, project: $p, path: $k, state: $s,
                updated_at: $t, term: $term, tty: $tty, entry: $entry, pid: $cpid})' \
    "$sf" > "$sf.tmp.$$" && mv "$sf.tmp.$$" "$sf"
  printf '%s\n' "$state" > "$sfile"
fi
printf '%s\n' "$state" > "$pfile"
exit 0
