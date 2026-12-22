#!/usr/bin/env bash
# Phase 8, weekly: an agent reads a week of evidence and proposes factory changes on a branch.
# The change must pass tests/test.sh here; you merge only after bench/report.sh --gate shows no regression.
#   improve.sh
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"
cd "$FACTORY"
[ -z "$(git status --porcelain)" ] || die "factory repo has uncommitted changes"
since=$(date -d '7 days ago' +%F)
dir=$DATA/improve/$(date +%F); mkdir -p "$dir"
{ cat prompts/IMPROVE.md
  printf '\n## Runs and items since %s\n\n```json\n' "$since"
  jq -c --arg s "$since" 'select(.ts >= $s and .kind != "triage") | del(.sessions)' "$DATA/runs.jsonl" 2>/dev/null
  printf '```\n\n## Judge flags\n\n```json\n'
  jq -c --arg s "$since" 'select(.ts >= $s and .flag == true)' "$DATA/scores.jsonl" 2>/dev/null
  printf '```\n\n## Failure logs of failed or blocked items\n'
  for f in $(find "$DATA/runs" -newermt "$since" \( -name failure.txt -o -name item.md \) 2>/dev/null | grep failure.txt); do
    printf '\n### %s\n\n```\n' "${f#$DATA/runs/}"; head -n 40 "$f"; printf '```\n'
  done
} | head -c 300000 > "$dir/prompt.md"
branch=improve/$(date +%F)
git checkout -q -b "$branch" || die "branch $branch exists"
read -r model effort budget <<<"$(role_route improve)"
out=$(ALLOW_TOOLS="Read;Edit;Write;Grep;Glob;Bash(bash tests/test.sh);Bash(git add *);Bash(git commit *);Bash(git diff *);Bash(git status)" \
  SYSTEM_FILE=$FACTORY/README.md "$here/agent.sh" impl "$model" "$effort" "$budget" "$dir/prompt.md")
printf '%s\n' "$out" > "$dir/result.json"
git checkout -q -- . && git clean -fdq
if [ "$(git rev-list --count main..HEAD)" = 0 ]; then
  git checkout -q main; git branch -q -D "$branch"; echo "no change proposed"; exit 0
fi
if ! bash tests/test.sh > "$dir/tests.log" 2>&1; then
  notify "improve: $branch fails tests/test.sh; see $dir/tests.log"; git checkout -q main; exit 1
fi
jq -r '.result // ""' <<<"$out" > "$dir/pr-body.md"
git checkout -q main
notify "improve: $branch ready. Run bench/replay.sh on it, then bench/report.sh --gate <baseline> <new> before merging. Body: $dir/pr-body.md"
if [ "${PUSH:-0}" = 1 ]; then
  git push -q -u origin "$branch" && gh pr create --base main --head "$branch" --title "improve: $(date +%F)" --body-file "$dir/pr-body.md"
fi
