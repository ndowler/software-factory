#!/usr/bin/env bash
# Fresh-context review of one item: it sees the item, the diff and the artifacts, with read-only tools,
# and answers through a JSON schema so run.sh can branch on the verdict.
#   review.sh <item-dir> <item-id> <base-sha>     run inside the repo; prints the agent's JSON result
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"
dir=$1 id=$2 base=$3
# Smallest file diffs first so a huge lockfile cannot push code out; a file cut at the total cap gets a marker.
capped_diff() {
  local base=$1 left=$2 rec f n
  while IFS= read -r -d '' f; do
    printf '%s %s\0' "$(git diff --no-renames "$base" HEAD -- "$f" | wc -c)" "$f"
  done < <(git diff --no-renames --name-only -z "$base" HEAD || true) | sort -z -n -s |
  while IFS= read -r -d '' rec; do
    [ "$left" -gt 0 ] || break
    f=${rec#* } n=${rec%% *}
    git diff --no-renames "$base" HEAD -- "$f" | head -c "$left" || true
    if [ "$n" -gt "$left" ]; then printf '\n... diff of %s cut at %s bytes\n' "$f" "$left"; left=0; else left=$((left - n)); fi
  done
}
read -r model effort budget <<<"$(role_route review)"
budget=$(awk -v b="$budget" -v l="${LEFT_USD:-$budget}" 'BEGIN { printf "%s", (b < l) ? b : l }')
{ cat "$FACTORY/prompts/REVIEW.md"
  printf '\n## Item %s\n\n' "$id"; cat "$dir/item.md"
  printf '\n## Artifacts (read them under .loop/artifacts/%s/)\n\n' "$id"
  ls -1 ".loop/artifacts/$id" 2>/dev/null | sed 's/^/- /'
  if [ -f ".loop/artifacts/$id/routes.txt" ]; then printf '\nroutes.txt:\n'; cat ".loop/artifacts/$id/routes.txt"; fi
  printf '\n## Diff\n\n```diff\n'; capped_diff "$base" 200000; printf '\n```\n'
} > "$dir/review-prompt.md"
# exec: a TERM sent to this script reaches timeout and the CLI directly.
SCHEMA_FILE=$FACTORY/schemas/review.json SYSTEM_FILE=$PWD/CLAUDE.md \
  exec "$here/agent.sh" read "$model" "$effort" "$budget" "$dir/review-prompt.md"
