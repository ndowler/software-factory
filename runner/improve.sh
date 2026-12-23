#!/usr/bin/env bash
# The factory improves itself, round after round, until it can no longer be caught out.
#   improve.sh          env: IMPROVE_USD (25) total cap, IMPROVE_ROUNDS (8), IMPROVE_DRY (2) clean rounds to finish
# One round:
#   find    one agent per lens (prompts/lenses.txt), in parallel, each writes tests that fail on today's code
#   prove   this script runs each test: a finding whose test does not fail is thrown out
#   admit   a fresh read-only agent throws out unfair tests and defects that do not matter
#   fix     the factory runs on itself: run.sh fixes one finding at a time, with the whole suite as its verifier
# The tests stay, so the bar only goes up, and the next round runs on the improved runner. The loop works in a clone
# under $FACTORY_DATA/improve/<id>; you get a branch improve/<id> to review. Agents cannot edit this script, existing
# tests, prompts, routing or judges: whatever decides "better" is out of their reach.
# Stop reasons: BAR_MET (every lens clean for IMPROVE_DRY rounds, nothing left open) | OPEN_FINDINGS (clean, but some
#               findings could not be fixed) | BUDGET_USD MAX_ROUNDS AGENT_ERROR INTERRUPTED
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"
usd=${IMPROVE_USD:-25} rounds=${IMPROVE_ROUNDS:-8} need=${IMPROVE_DRY:-2}
[ -z "$(git -C "$FACTORY" status --porcelain)" ] || die "the factory repo has uncommitted changes"
mkdir -p "$DATA/locks"; REPO=improve; lock_app || die "another improve run is going"

id=$(date +%Y%m%d-%H%M%S)-$$ branch="" spent=0 dry=0 round=0
branch=improve/$id dir=$DATA/improve/$id; ws=$dir/factory inner=$dir/data known=$dir/findings.jsonl
mkdir -p "$inner"; : > "$known"
exec > >(tee -a "$dir/improve.log") 2>&1
git clone -q "$FACTORY" "$ws" && cd "$ws" || die "clone failed"
base=$(git rev-parse HEAD)
git checkout -q -b "$branch"
# Without a remote, run.sh starts from this clone's own branch.
git remote remove origin
for k in user.name user.email; do git config "$k" "$(git -C "$FACTORY" config "$k")"; done

# The clone is an app of its own factory. IMPROVE_LEFT is what remains of the total cap at the start of each fix.
gate="runner/improve.sh tests/test.sh tests/lib.sh tests/stub-claude.sh prompts/ judges/ schemas/ routing.json repos/ .github/"
mkdir -p repos
cat > repos/self.env <<EOF
REPO_DIR='$ws'
BASE_BRANCH=$branch
VERIFY='bash tests/test.sh'
PROTECT='$gate'
PROTECT_EXISTING=tests/
ALLOW_TOOLS='Read;Edit;Write;Grep;Glob;Bash(bash tests/test.sh);Bash(bash tests/test.sh *);Bash(git status);Bash(git diff *);Bash(git log *);Bash(git add *);Bash(git commit *);Bash(mkdir -p .loop/*)'
MAX_ITERS=8
MAX_ITEMS=3
MAX_USD_RUN=\$IMPROVE_LEFT
DAILY_USD_CAP=999999
AGENT_TIMEOUT=25m
VERIFY_TIMEOUT=10m
EOF
echo repos/self.env >> .git/info/exclude; echo .loop/ >> .git/info/exclude

charge() { spent=$(add "$spent" "${1:-0}"); }
left() { awk -v a="$usd" -v b="$spent" 'BEGIN { d = a - b; printf "%.2f", (d > 0 ? d : 0) }'; }
count() { jq -s --arg s "$1" 'map(select(.status == $s)) | length' "$known"; }
note() { jq -c --argjson r "$round" --arg s "$2" --arg w "$3" '. + {round: $r, status: $s, why: $w}' <<<"$1" >> "$known"; }

finish() {
  trap - INT TERM; kill $(jobs -p) 2>/dev/null
  local stop=$1 n; n=$(git -C "$ws" rev-list --count "$base..$branch")
  { printf '# Improve run %s\n\nStopped: %s after %s rounds, $%s spent. ' "$id" "$stop" "$round" "$spent"
    printf 'Fixed %s, still open %s, thrown out %s.\n\n| Round | Lens | Finding | Status | Why |\n|---|---|---|---|---|\n' \
      "$(count fixed)" "$(count open)" "$(count rejected)"
    jq -r '"| \(.round) | \(.lens) | \(.title) | \(.status) | \(.why | gsub("[|\\n]"; " ") | .[0:200]) |"' "$known"
  } > "$dir/report.md"
  [ "$n" = 0 ] || git -C "$FACTORY" fetch -q "$ws" "$branch:$branch"
  log_row --arg ts "$(date -Is)" --arg run "$id" --arg stop "$stop" --argjson rounds "$round" --argjson commits "$n" \
    --argjson fixed "$(count fixed)" --argjson open "$(count open)" --argjson cost "$spent" \
    '{kind: "improve", ts: $ts, run: $run, stop: $stop, rounds: $rounds, commits: $commits, fixed: $fixed, open: $open, cost_usd: $cost}'
  echo "STOP_REASON=$stop run=$id rounds=$round fixed=$(count fixed) open=$(count open) spent_usd=$spent branch=$branch report=$dir/report.md"
  notify "improve $id stopped: $stop, $(count fixed) fixed, $(count open) open. Branch $branch, report $dir/report.md"
  if [ "${PUSH:-0}" = 1 ] && [ "$n" != 0 ]; then
    (cd "$FACTORY" && git push -q -u origin "$branch" && gh pr create --head "$branch" --title "improve: $id" --body-file "$dir/report.md") ||
      notify "improve $id: push or PR failed"
  fi
  case $stop in BAR_MET) exit 0 ;; *) exit 1 ;; esac
}
trap 'finish INTERRUPTED' INT TERM

evidence() {  # what went wrong in real runs over the last week, for the evidence lens
  local since; since=$(date -d '7 days ago' +%F)
  [ -s "$DATA/runs.jsonl" ] || return 0
  jq -c --arg s "$since" 'select(.ts >= $s and ((.kind == "item" and .outcome != "done") or
    (.kind == "run" and (.stop | IN("SUCCESS", "ITEM_CAP", "NO_WORK") | not)))) | del(.sessions)' "$DATA/runs.jsonl" | tail -n 200
  find "$DATA/runs" -name failure.txt -newermt "$since" 2>/dev/null | head -n 20 | while read -r f; do
    printf '\n%s\n' "${f#"$DATA/runs/"}"; head -n 30 "$f"
  done
}

fails() {  # fails <repo> <case>: the test runs to its end, twice, and reports a failed check both times
  local o
  for _ in 1 2; do
    o=$(cd "$1" && bash tests/test.sh "$2" 2>&1) && return 1
    grep -aq '^FAIL ' <<<"$o" && ! grep -aq 'did not finish, or checked nothing' <<<"$o" || return 1
  done
}

hunt() {  # hunt <lens> <lens text> <budget>: find, prove, admit. Leaves one <n>.json per finding, with a verdict.
  local d=$dir/round-$round/$1 model effort budget f c n=0 out
  { cat prompts/FIND.md; printf '\n## Already known\n\n'; cat "$rd/known"
    printf '\n## Your lens: %s\n\n%s\n' "$1" "$2"; } > "$d/prompt.md"
  read -r model effort budget <<<"$(role_route find)"
  budget=$(awk -v a="$budget" -v b="$3" 'BEGIN { print (a < b ? a : b) }')
  (cd "$d/wt" && ALLOW_TOOLS="Read;Grep;Glob;Write;Edit;Bash(bash tests/test.sh *)" SCHEMA_FILE=$ws/schemas/find.json \
    AGENT_TIMEOUT=25m "$ws/runner/agent.sh" impl "$model" "$effort" "$budget" "$d/prompt.md") > "$d/find.out" 2> "$d/find.err"
  jq -e '.structured_output.findings' "$d/find.out" > /dev/null 2>&1 || { echo "    $1: finder gave no answer"; return; }
  touch "$d/answered"
  while read -r f; do
    n=$((n + 1)); c=$(jq -r .case <<<"$f"); f=$(jq -c --arg l "$1" '. + {lens: $l}' <<<"$f")
    if ! [[ $c =~ ^[a-z0-9][a-z0-9-]*$ ]] || [ ! -f "$d/wt/tests/cases/$c.sh" ] || [ -f "$ws/tests/cases/$c.sh" ]; then
      jq -c '. + {verdict: "rejected", reason: "no new test file by that name"}' <<<"$f" > "$d/$n.json"; continue
    fi
    cp "$d/wt/tests/cases/$c.sh" "$d/$n.test"
    # Only the test counts: a finder that also changed code would be proving a defect it made.
    git -C "$d/wt" checkout -q -- .
    fails "$d/wt" "$c" || { jq -c '. + {verdict: "rejected", reason: "its test does not fail"}' <<<"$f" > "$d/$n.json"; continue; }
    { cat prompts/ADMIT.md; printf '\n## Report\n\n'; jq . <<<"$f"; printf '\n## tests/cases/%s.sh\n\n' "$c"; cat "$d/$n.test"; } > "$d/$n.admit.md"
    read -r model effort budget <<<"$(role_route admit)"
    out=$(cd "$d/wt" && SCHEMA_FILE=$ws/schemas/judge.json "$ws/runner/agent.sh" read "$model" "$effort" "$budget" "$d/$n.admit.md" 2>> "$d/find.err")
    printf '%s\n' "$out" > "$d/$n.admit.out"
    # No usable verdict is not a clean lens: leave "answered" off so the round cannot count as dry.
    jq -e '.structured_output.flag | type == "boolean"' <<<"$out" > /dev/null 2>&1 || rm -f "$d/answered"
    jq -c --argjson v "$(jq -c '.structured_output // {}' <<<"$out" 2>/dev/null || echo '{}')" \
      '. + {verdict: (if $v.flag == true then "admitted" else "rejected" end), reason: ($v.reason // "no verdict")}' <<<"$f" > "$d/$n.json"
  done < <(jq -c '.structured_output.findings[]' "$d/find.out")
}

fix() {  # fix <finding.json>: commit the failing test, let the factory make it pass, keep both or neither
  local f c t before br item
  f=$(cat "$1"); c=$(jq -r .case <<<"$f"); t=${1%.json}.test; before=$(git rev-parse HEAD)
  [ ! -f "tests/cases/$c.sh" ] || c=$c-$round
  cp "$t" "tests/cases/$c.sh"; git add tests/cases && git commit -qm "test: $(jq -r .title <<<"$f")" || return
  if ! fails "$ws" "$c"; then
    if bash tests/test.sh "$c" > /dev/null 2>&1; then note "$f" fixed "an earlier fix covers it; the test stays"
    else git reset -q --hard "$before"; note "$f" rejected "its test is flaky"; fi
    return
  fi
  item=$(jq -c --arg c "$c" '{title, type: "bug", scope: "\(.scope), tests/cases/", context: "\(.cause) Promise: \(.promise) Harm: \(.harm)",
    done_when: "bash tests/test.sh \($c) passes; bash tests/test.sh exits 0", proof: "the output of bash tests/test.sh \($c)",
    test: "tests/cases/\($c).sh exists and fails now. Fix the root cause in the code, not the test."}' <<<"$f")
  export FACTORY_DATA=$inner; IMPROVE_LEFT=$(left); export IMPROVE_LEFT
  bash -c '. runner/lib.sh; load_repo self; append_item "$1"' _ "$item" > /dev/null
  "$ws/runner/run.sh" self 2>&1 | sed 's/^/      /'
  charge "$(jq -s 'map(select(.kind == "run")) | last | .cost_usd // 0' "$inner/runs.jsonl")"
  export FACTORY_DATA=$DATA
  br=$(cat "$inner/pending/self" 2>/dev/null); rm -f "$inner/pending/self"
  if [ -n "$br" ] && git merge -q --ff-only "$br" && ! fails "$ws" "$c" && bash tests/test.sh "$c" > /dev/null 2>&1; then
    note "$f" fixed "$(git rev-parse --short HEAD)"
  else
    git reset -q --hard "$before"; note "$f" open "see $(ls -d "$inner"/runs/*/ | tail -n 1)run.log"
  fi
  [ -z "$br" ] || git branch -q -D "$br"
  if grep -q AGENT_ERROR "$inner/paused/self" 2>/dev/null; then finish AGENT_ERROR; fi
  rm -f "$inner/paused/self"
}

echo "=== improve $id from $(git rev-parse --short HEAD), cap \$$usd"
bash tests/test.sh > "$dir/baseline.log" 2>&1 || die "the suite is red before the first round; see $dir/baseline.log"
while :; do
  [ "$round" -lt "$rounds" ] || finish MAX_ROUNDS
  ge "$spent" "$usd" && finish BUDGET_USD
  round=$((round + 1)); rd=$dir/round-$round; mkdir -p "$rd"
  cp prompts/lenses.txt "$rd/lenses"
  # What earlier runs settled counts too. What they left open does not: that is still a defect.
  { find "$DATA/improve" -maxdepth 2 -name findings.jsonl ! -path "$known" -exec cat {} + | jq -c 'select(.status != "open")'; cat "$known"; } |
    jq -r '"- \(.title) (\(.status)\(if .status == "rejected" then ": " + (.why | gsub("\\s+"; " ") | .[0:400]) else "" end))"' > "$rd/known"
  ev=$(evidence); [ -z "$ev" ] || printf 'evidence|Real runs. These items and runs failed in the last week; find the factory defects behind them, not the defects of the product repos: %s\n' "$(head -c 60000 <<<"$ev" | tr '\r\n' '  ')" >> "$rd/lenses"
  lenses=$(grep -c . "$rd/lenses")
  share=$(awk -v l="$(left)" -v n="$lenses" 'BEGIN { printf "%.2f", l / n }')
  echo "=== round $round: $lenses lenses, \$$(left) left"
  while IFS='|' read -r name text; do
    mkdir -p "$rd/$name"; git worktree add -q --detach "$rd/$name/wt" "$branch" || continue
    hunt "$name" "$text" "$share" < /dev/null &
  done < "$rd/lenses"
  wait $(jobs -p)
  git worktree list --porcelain | sed -n 's/^worktree //p' | grep "/round-$round/" | while read -r w; do git worktree remove --force "$w"; done
  for f in "$rd"/*/*.out; do
    # An agent killed before it reported a cost is charged its whole share, so the cap cannot fail open.
    c=$(jq -r '.total_cost_usd // empty' "$f" 2>/dev/null); charge "${c:-$share}"
  done
  answered=$(ls "$rd"/*/answered 2>/dev/null | wc -l) admitted=0
  for f in "$rd"/*/[0-9].json; do
    [ -f "$f" ] || continue
    if [ "$(jq -r .verdict "$f")" = admitted ]; then admitted=$((admitted + 1)); else note "$(cat "$f")" rejected "$(jq -r .reason "$f")"; fi
  done
  echo "    $answered of $lenses lenses answered, $admitted findings admitted, \$$spent spent"
  [ "$answered" -gt 0 ] || finish AGENT_ERROR
  for f in "$rd"/*/[0-9].json; do
    [ -f "$f" ] && [ "$(jq -r .verdict "$f")" = admitted ] || continue
    if ge "$spent" "$usd"; then note "$(cat "$f")" open "the budget ran out before it was tried"; continue; fi
    echo "  - $(jq -r '"[\(.lens)] \(.title)"' "$f")"
    fix "$f"
  done
  # A lens that gave no answer proves nothing, so only a round where every lens answered can count as clean.
  if [ "$admitted" -gt 0 ]; then dry=0; elif [ "$answered" = "$lenses" ]; then dry=$((dry + 1)); fi
  if [ "$dry" -ge "$need" ]; then [ "$(count open)" = 0 ] && finish BAR_MET; finish OPEN_FINDINGS; fi
done
