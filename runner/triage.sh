#!/usr/bin/env bash
# Rewrites one raw input (issue, inbox note, failing check) into a queue item, or files it as needs-human.
#   triage.sh <repo> <source-label> <raw-file> [forced-type]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"
load_repo "$1"
src=$2 raw=$3 forced=${4:-}
read -r model effort budget <<<"$(role_route triage)"
budget=$(awk -v b="$budget" -v d="${DAILY_USD_CAP:-30}" -v s="$(spent_today)" 'BEGIN { l = d - s; printf "%.4f", (b < l) ? b : l }')
ge 0 "$budget" && { echo "daily cap reached: $src not triaged" >&2; exit 1; }
p=$(mktemp)
{ cat "$FACTORY/prompts/TRIAGE.md"; printf '\n## Source: %s\n\n' "$src"; cat "$raw"; } > "$p"
cd "$REPO_DIR"
rc=0
out=$(SCHEMA_FILE=$FACTORY/schemas/triage.json SYSTEM_FILE=$REPO_DIR/CLAUDE.md "$here/agent.sh" read "$model" "$effort" "$budget" "$p") || rc=$?
rm -f "$p"
cost=$(jq -r '.total_cost_usd // empty' <<<"$out" 2>/dev/null) || cost=
# Killed (timeout 124, SIGKILL 137) without a reported cost: charge the whole budget. A reported 0 stays 0.
case $rc in 0|2|126|127) ;; *) [ -n "$cost" ] || cost=$budget ;; esac  # 2/126/127: the CLI never started, nothing was spent
log_row --arg ts "$(date -Is)" --arg repo "$REPO" --arg src "$src" --argjson cost "${cost:-0}" \
  --arg decision "$(jq -r '.structured_output.decision // "error"' <<<"$out" 2>/dev/null || echo error)" \
  '{kind: "triage", ts: $ts, repo: $repo, source: $src, decision: $decision, cost_usd: $cost}'
[ "$rc" = 0 ] || { echo "triage failed for $src" >&2; exit 1; }
item=$(jq -c --arg t "$forced" '.structured_output | if $t != "" then .type = $t else . end
  | if .decision == "item" and ((.title // "") == "" or (.scope // "") == "" or (.done_when // "") == "")
    then .decision = "needs-human" | .reason = "triage left title, scope or done_when empty: \(.reason)" else . end' <<<"$out")
case $(jq -r .decision <<<"$item") in
  item)
    id=$(append_item "$(jq -c --arg src "$src" '. + {from: $src}' <<<"$item")")
    echo "queued $id from $src" ;;
  needs-human)
    { printf '## %s (%s)\n\n%s\n\n' "$src" "$(date +%F)" "$(jq -r .reason <<<"$item")"; sed 's/^/> /' "$raw"; echo; } >> "$DATA/needs-human.md"
    notify "$REPO: $src needs a decision: $(jq -r .reason <<<"$item")"
    echo "needs-human: $src" ;;
  *) echo "triage returned no decision for $src" >&2; exit 1 ;;
esac
