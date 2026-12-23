# Shared helpers, sourced by the runner scripts. Queue format: prompts/ITEM_TEMPLATE.md.
# Item states: "- [ ]" open, "- [x]" done, "- [!]" blocked or failed (a person reopens it).

FACTORY=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
ROUTING=$FACTORY/routing.json
# Machine-wide settings (FACTORY_DATA, FACTORY_AUTH, NOTIFY_CMD, ...) without exporting env vars by hand.
if [ -f "$FACTORY/factory.local.env" ]; then set -a; . "$FACTORY/factory.local.env"; set +a; fi
DATA=${FACTORY_DATA:-$HOME/factory-data}

die() { echo "factory: $*" >&2; exit 2; }

# An app is a repo registered with `factory init` ($DATA/apps/<name> holds its path; the repo carries its own
# .factory/config.env), or repos/<name>.env in this repo. A registered repo wins, so plugging in a repo on this
# machine overrides a repos/ entry written for another host.
app_list() { { ls "$FACTORY/repos" 2>/dev/null | sed -n 's/\.env$//p'; ls "$DATA/apps" 2>/dev/null; } | sort -u; }
app_env() {
  if [ -f "$DATA/apps/$1" ]; then echo "$(cat "$DATA/apps/$1")/.factory/config.env"
  elif [ -f "$FACTORY/repos/$1.env" ]; then echo "$FACTORY/repos/$1.env"
  else return 1; fi
}

# load_repo <name>: sources the app's config and sets REPO, QUEUE, WT and the per-app data paths.
load_repo() {
  REPO=$1
  local env; env=$(app_env "$REPO") || die "no app named '$REPO' (factory init inside the repo registers it)"
  [ -f "$env" ] || die "no $env"
  [ -f "$DATA/apps/$REPO" ] && REPO_DIR=$(cat "$DATA/apps/$REPO")
  local iters=${MAX_ITERS-}  # the caller's MAX_ITERS (supervised start) beats the config's
  set -a; . "$env"; set +a
  [ -n "$iters" ] && MAX_ITERS=$iters
  : "${REPO_DIR:?REPO_DIR missing in $env}" "${BASE_BRANCH:?BASE_BRANCH missing in $env}" \
    "${VERIFY:?VERIFY missing in $env: set the command that exits 0 when the repo is green}" "${ALLOW_TOOLS:?ALLOW_TOOLS missing in $env}"
  QUEUE=$DATA/queue/$REPO.md
  WT=$DATA/worktrees/$REPO
  mkdir -p "$DATA/queue" "$DATA/runs" "$DATA/inbox" "$DATA/seen" "$DATA/pending" "$DATA/paused" "$DATA/locks"
  touch "$QUEUE" "$DATA/seen/$REPO.txt"
}

# recover_killed: a run killed outright left a checkpoint; cut its branch back to the last passed item and report it for review.
recover_killed() {
  # A killed run's checkpointed spend moves from its inflight file into runs.jsonl, so reports see it and spent_today counts it once.
  local f c killed=
  for f in "$DATA/inflight/"????????-??????-"$REPO"; do
    [ -f "$f" ] || continue
    killed="$killed $(basename "$f")"
    c=$(cat "$f")
    log_row --arg ts "$(date -Is -r "$f")" --arg run "$(basename "$f")" --arg repo "$REPO" --argjson cost "${c:-0}" \
      '{kind: "item", ts: $ts, run: $run, repo: $repo, item: "", type: "", title: "", model: "", effort: "", outcome: "killed",
        attempts: 0, impl_cost_usd: $cost, verify_cost_usd: 0, cost_usd: $cost, duration_s: 0, verify_s: 0, verify_ok: false,
        review: "", fixes: "", sessions: []}' && rm -f "$f"
    # finish() never ran: write the run row it would have, so reports count this run and its stop reason.
    jq -Rn --arg run "$(basename "$f")" '[inputs | fromjson? | select(type == "object" and .kind == "item" and .run == $run)]' "$DATA/runs.jsonl" > "$f.items" &&
    log_row --arg ts "$(date -Is)" --arg run "$(basename "$f")" --arg repo "$REPO" --slurpfile items "$f.items" \
      '$items[0] as $i | {kind: "run", ts: $ts, run: $run, repo: $repo, stop: "KILLED", iterations: ($i | map(.attempts) | add // 0),
        items_done: ($i | map(select(.outcome == "done")) | length), commits: ($i | map(select(.outcome == "done")) | length),
        cost_usd: ($i | map(.cost_usd) | add // 0), duration_s: 0, branch: ("factory/" + $run)}'
    rm -f "$f.items"
  done
  if [ ! -f "$DATA/active/$REPO" ]; then
    # Killed before any item passed: its uncommitted leftovers are the dead run's, not the operator's.
    if [ -n "$killed" ] && [ -d "$WT" ]; then
      local base=$BASE_BRANCH mb patch
      git -C "$WT" rev-parse -q --verify "origin/$BASE_BRANCH" >/dev/null && base=origin/$BASE_BRANCH
      mkdir -p "$DATA/killed"
      git -C "$WT" add -A >/dev/null 2>&1
      patch=$DATA/killed/$(date +%Y%m%d-%H%M%S)-$REPO.patch
      mb=$(git -C "$WT" merge-base HEAD "$base" 2>/dev/null) &&
        git -C "$WT" diff --cached --binary "$mb" > "$patch" 2>/dev/null
      [ -s "$patch" ] || rm -f "$patch"
      git -C "$WT" reset -q --hard; git -C "$WT" clean -fdq
      git -C "$WT" checkout -q --detach &&
        for f in $killed; do git -C "$REPO_DIR" branch -q -D "factory/$f" 2>/dev/null; done
    fi
    return 0
  fi
  local abr asha; read -r abr asha < "$DATA/active/$REPO"
  # Everything the killed item did past the last passed commit (committed or not) is saved before the reset.
  mkdir -p "$DATA/killed"
  git -C "$WT" add -A >/dev/null 2>&1
  local patch; patch=$DATA/killed/$(date +%Y%m%d-%H%M%S)-$REPO.patch
  git -C "$WT" diff --cached --binary "$asha" > "$patch" 2>/dev/null
  [ -s "$patch" ] || rm -f "$patch"
  git -C "$WT" reset -q --hard; git -C "$WT" clean -fdq
  git -C "$WT" checkout -q --detach "$asha" &&
    git -C "$REPO_DIR" branch -q -f "$abr" "$asha" &&
    echo "$abr" >> "$DATA/pending/$REPO" && rm -f "$DATA/active/$REPO" &&
    echo "$REPO: recovered killed run's passed work on branch $abr, waiting for review"
}

# lock_app [wait-seconds]: one process per app at a time, so apps run in parallel but never twice.
# mkdir is atomic everywhere (flock is missing on Git for Windows); a lock whose pid is gone is stale.
lock_app() {
  [ "${FACTORY_LOCK_HELD:-}" = "$REPO" ] && return 0
  local d=$DATA/locks/$REPO waited=0
  until mkdir "$d" 2>/dev/null; do
    if ! kill -0 "$(cat "$d/pid" 2>/dev/null)" 2>/dev/null; then sleep 1; kill -0 "$(cat "$d/pid" 2>/dev/null)" 2>/dev/null || rm -rf "$d"; continue; fi
    [ "$waited" -ge "${1:-0}" ] && return 1
    sleep 10; waited=$((waited + 10))
  done
  echo "$BASHPID" > "$d/pid"
  export FACTORY_LOCK_HELD=$REPO
  trap 'rm -rf "$DATA/locks/$REPO"' EXIT
}

# next_item: line number of the open item to work on next: by type rank (routing.json "order"), then file order.
next_item() {
  awk -v order="$(jq -r '.order | join(" ")' "$ROUTING")" '
    BEGIN { n = split(order, o, " "); for (k = 1; k <= n; k++) rank[o[k]] = k }
    function flush() { if (hl) { r = (t in rank) ? rank[t] : n + 1; if (!best || r < br) { best = hl; br = r } } hl = 0; t = "" }
    /^- \[ \] / { flush(); hl = NR; next }
    /^[^ \t]/   { flush(); next }
    hl && tolower($0) ~ /^[ \t]+- *type: */ { v = $0; sub(/^[ \t]+- *[Tt]ype: */, "", v); gsub(/[ \t\r]+$/, "", v); t = tolower(v) }
    END { flush(); print best }' "$QUEUE"
}

open_count() { grep -c '^- \[ \] ' "$QUEUE" || true; }

# item_block <line>: the item header plus its indented lines.
item_block() { awk -v s="$1" 'NR == s { print; next } NR > s { if (/^[ \t]/ || /^$/) print; else exit }' "$QUEUE"; }

# field <key> < block: value of the first "  - key: value" line, case-insensitive.
field() { sed -n "s/^[ \t]*- *$1: *//Ip" | head -n1 | tr -d '\r' | sed 's/ *$//'; }

item_title() { head -n1 | sed 's/^- \[.\] //' | tr -d '\r'; }

# item_id < block: the "id:" field, else a hash of the title.
item_id() {
  local b id; b=$(cat)
  id=$(field id <<<"$b")
  # The id becomes a path that run.sh deletes, so anything but a plain name falls back to the hash.
  [[ $id =~ ^[A-Za-z0-9_-]+$ ]] && { echo "$id"; return; }
  item_title <<<"$b" | sha1sum | cut -c1-8
}

# set_state <line> <x|!> <note>: flips an open item and records why under its header. The note goes through the
# environment because awk -v would turn a literal "\n" from an agent into a real line.
set_state() {
  local tmp; tmp=$(mktemp)
  NOTE=$3 awk -v l="$1" -v c="$2" 'NR == l { sub(/^- \[ \]/, "- [" c "]"); print; print "  - result: " ENVIRON["NOTE"]; next } 1' "$QUEUE" > "$tmp" && cat "$tmp" > "$QUEUE"
  rm -f "$tmp"
}

# line_of <id>: current line of the open item with this id (the queue may have been edited since it was picked).
# With a block as $2, the open item with that exact text wins over earlier items sharing the id (equal titles).
line_of() {
  local l first=""
  for l in $(awk '/^- \[ \] / { print NR }' "$QUEUE"); do
    [ "$(item_block "$l" | item_id)" = "$1" ] || continue
    [ -z "$first" ] && first=$l
    [ -n "${2:-}" ] && [ "$(item_block "$l")" = "$2" ] && { echo "$l"; return; }
  done
  echo "$first"
}

new_id() { printf '%s' "$*$RANDOM$(date +%s%N)" | sha1sum | cut -c1-8; }

# append_item <json>: renders a triage or review item object into the queue (fields: title, type, scope,
# done_when, proof, test, context, ambiguous, from). The script writes the format, so it never drifts.
append_item() {
  local id; id=$(new_id "$1")
  [ -s "$QUEUE" ] && [ -n "$(tail -c1 "$QUEUE")" ] && echo >> "$QUEUE"
  # Field text can come from an untrusted issue: a newline in it could forge an "- id:" or "- model:" line.
  jq -r --arg id "$id" 'map_values(if type == "string" then gsub("[\\r\\n]+"; " ") else . end) |
    "- [ ] \(.title)",
    "  - id: \($id)",
    "  - type: \(.type // "feature")",
    "  - Scope: \(.scope)",
    (if .context or .detail then "  - Context: \([.context, .detail] | map(select(.)) | join(" "))" else empty end),
    "  - Done when: \(.done_when)",
    "  - Proof: \(.proof // "the verifier output")",
    (if .test then "  - Test: \(.test)" else empty end),
    (if .ambiguous then "  - model: opus" else empty end),
    (if .from then "  - from: \(.from)" else empty end),
    ""' <<<"$1" >> "$QUEUE"
  echo "$id"
}

# route <type>: "model effort budget" for an item type.
route() { jq -r --arg t "$1" '(.types[$t] // .types.feature) | "\(.model) \(.effort) \(.budget_usd)"' "$ROUTING"; }
role_route() { jq -r --arg r "$1" '.roles[$r] | "\(.model) \(.effort) \(.budget_usd)"' "$ROUTING"; }

# next_rung <model:effort>: the escalation step after this one, or empty when the ladder is exhausted.
# A Sonnet item moves to Opus at medium rather than raising Sonnet's effort.
next_rung() {
  jq -r --arg cur "$1" '.escalate as $e | ([range(0; $e | length) | select($e[.] == $cur)][0] // -1) as $i | $e[$i + 1] // empty' "$ROUTING"
}

add() { awk -v a="$1" -v b="$2" 'BEGIN { printf "%.4f", a + b }'; }
ge()  { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a >= b) }'; }

# spent_today: dollars logged today across all rows except run summaries (which repeat item costs).
# Plus the checkpoints ($DATA/inflight/<run>) of items still running or killed before record_item.
spent_today() {
  local today logged=0 f c; today=$(date +%F)
  # $1 (optional): a run id whose own spend is left out.
  [ -f "$DATA/runs.jsonl" ] && logged=$(jq -Rn --arg d "$today" --arg x "${1:-}" '[inputs | fromjson? | select(type == "object" and .kind != "run" and .run != $x and ((.ts // "") | startswith($d))) | .cost_usd // 0] | add // 0' "$DATA/runs.jsonl")
  # by mtime: a run started before midnight and killed after it still spent today
  while IFS= read -r f; do
    [ -n "${1:-}" ] && [ "${f##*/}" = "$1" ] && continue
    c=$(cat "$f"); logged=$(add "$logged" "${c:-0}")
  done < <(find "$DATA/inflight" -maxdepth 1 -type f -newermt "$today" 2>/dev/null)
  echo "$logged"
}

# triage_new <key> <forced-type> < raw text: triages each input once.
triage_new() {
  local key=$1 forced=$2 tmp
  grep -qxF "$key" "$DATA/seen/$REPO.txt" && return 0
  # Daily cap reached: leave the input unseen so a later dispatch triages it.
  ge "$(spent_today)" "${DAILY_USD_CAP:-30}" && { echo "daily cap reached: $key not triaged" >&2; return 1; }
  tmp=$(mktemp); cat > "$tmp"
  "$FACTORY/runner/triage.sh" "$REPO" "$key" "$tmp" "$forced" && echo "$key" >> "$DATA/seen/$REPO.txt"
  rm -f "$tmp"
}

log_row() {
  # a truncated last row has no newline; start on a fresh line so this row stays parseable
  [ -s "$DATA/runs.jsonl" ] && [ -n "$(tail -c1 "$DATA/runs.jsonl")" ] && echo >> "$DATA/runs.jsonl"
  jq -cn "$@" >> "$DATA/runs.jsonl"
}

notify() {
  local msg="[factory] $*"
  echo "$(date -Is) $msg" >> "$DATA/notifications.log"
  [ -n "${NOTIFY_CMD:-}" ] && printf '%s\n' "$msg" | sh -c "$NOTIFY_CMD" || true
}

# in_window: true when the current hour is inside RUN_HOURS ("1-7", or "0-23" for always).
in_window() {
  [ -z "${RUN_HOURS:-}" ] && return 0
  local h lo hi; h=$((10#$(date +%H))); lo=${RUN_HOURS%-*}; hi=${RUN_HOURS#*-}
  if [ "$lo" -le "$hi" ]; then [ "$h" -ge "$lo" ] && [ "$h" -le "$hi" ]; else [ "$h" -ge "$lo" ] || [ "$h" -le "$hi" ]; fi
}
