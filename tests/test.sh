#!/usr/bin/env bash
# Exercises the runner (not improve.sh or PUSH=1) against a stub CLI in throwaway repos. Spends no tokens.
#   bash tests/test.sh
set -uo pipefail
SRC=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
pass=0 fail=0 LOG=/dev/null
ok()    { pass=$((pass + 1)); echo "ok   $1"; }
bad()   { fail=$((fail + 1)); echo "FAIL $1"; tail -n 15 "$LOG" | sed 's/^/     /'; }
check() { local name=$1; shift; if "$@"; then ok "$name"; else bad "$name"; fi; }

# A fresh copy of the factory, a data dir, a stub, and a tiny repo whose verifier fails while src/BROKEN exists.
setup() {
  T=$TMP/$1; mkdir -p "$T"
  cp -r "$SRC/bin" "$SRC/runner" "$SRC/prompts" "$SRC/schemas" "$SRC/judges" "$SRC/reports" "$SRC/routing.json" "$T/"
  mkdir -p "$T/repos" "$T/stub" "$T/data/queue"
  export FACTORY_DATA=$T/data STUB_DIR=$T/stub CLAUDE_BIN=$SRC/tests/stub-claude.sh
  : > "$T/stub/plan"; : > "$T/stub/calls.log"
  R=$T/repo; mkdir -p "$R/src" "$R/scripts" "$R/tests"
  (
    cd "$R" && git init -q -b main && git config user.email t@t && git config user.name t && git config core.autocrlf false
    printf '#!/usr/bin/env bash\n[ ! -f src/BROKEN ] || { echo "src/BROKEN must not exist"; exit 1; }\n' > scripts/verify.sh
    chmod +x scripts/verify.sh; echo a > tests/a.test; echo keep > src/keep.txt
    printf '.loop/\n' > .gitignore; echo "# test repo" > CLAUDE.md
    git add -A && git commit -qm init
  )
  {
    echo "REPO_DIR=$R"
    echo "BASE_BRANCH=main"
    echo "VERIFY=scripts/verify.sh"
    echo "PROTECT=scripts/verify.sh"
    echo "PROTECT_EXISTING=tests/"
    echo "ALLOW_TOOLS='Read;Edit;Bash(git commit *)'"
    echo "RUN_HOURS=\${RUN_HOURS:-}"
    echo "MAX_USD_RUN=${MAX_USD_RUN:-20}"
  } > "$T/repos/t.env"
  Q=$T/data/queue/t.md
  LOG=$T/out.log
}
item() {  # item <title> <type> [scope, "" for none] [extra line]
  printf -- '- [ ] %s\n  - type: %s\n' "$1" "$2" >> "$Q"
  local scope=${3-src/}
  [ -n "$scope" ] && printf '  - Scope: %s\n' "$scope" >> "$Q"
  [ -n "${4:-}" ] && printf '  %s\n' "$4" >> "$Q"
  echo >> "$Q"
}
plan()    { printf '%s\n' "$@" > "$T/stub/plan"; }
run()     { "$T/runner/run.sh" t > "$LOG" 2>&1; }
stop_is() { grep -q "STOP_REASON=$1 " "$LOG"; }
rows()    { jq -s "[.[] | $1] | length" "$T/data/runs.jsonl"; }
item_dir() { ls -d "$T"/data/runs/*/items/* | head -n1; }

setup happy
item "Add feature A" feature
item "Fix bug B" bug
plan ok review_pass ok review_fail ok review_pass
run
check "happy path ends SUCCESS"                  stop_is SUCCESS
check "bug ranks ahead of feature"               bash -c "grep -m1 '^=== \[1\]' '$LOG' | grep -q 'Fix bug B'"
check "first call routed sonnet/medium"          bash -c "head -n1 '$T/stub/calls.log' | grep -q -- '--model claude-sonnet-5-5 --effort medium'"
check "review finding queued and done"           grep -q '^- \[x\] Handle the empty case' "$Q"
check "three done item rows"                     [ "$(rows 'select(.kind == "item" and .outcome == "done")')" = 3 ]
check "verification spend recorded"              [ "$(jq -s '[.[] | select(.kind == "item") | .verify_cost_usd] | add * 100 | round' "$T/data/runs.jsonl")" = 90 ]
check "branch kept with 3 commits, back on main" bash -c "cd '$R' && [ \$(git rev-list --count main..\$(cat '$T/data/pending/t')) = 3 ] && [ \$(git branch --show-current) = main ]"

setup escalate
item "Fix bug" bug
plan break fix review_pass
run
check "verify failure escalates, then passes"    stop_is SUCCESS
check "retry ran on opus/medium"                 bash -c "sed -n 2p '$T/stub/calls.log' | grep -q -- '--model claude-opus-5-5 --effort medium'"
check "failure log fed to the retry prompt"      grep -q 'src/BROKEN must not exist' "$(item_dir)/prompt-2.md"
check "item row: 2 attempts, ended on opus"      [ "$(jq -s -r '.[] | select(.kind == "item") | "\(.attempts) \(.model)"' "$T/data/runs.jsonl")" = "2 opus" ]

setup stall
item "Fix bug" bug
plan nocommit nocommit
run
check "two empty iterations stop NO_PROGRESS"    stop_is NO_PROGRESS
check "stalled item marked [!]"                  grep -q '^- \[!\] Fix bug' "$Q"
check "run with no commits leaves no branch"     bash -c "cd '$R' && [ -z \"\$(git branch --list 'factory/*')\" ]"

setup ladder
item "Hard thing" feature "src/" "- model: opus"
plan break stillbroken stillbroken
run
check "exhausted ladder stops NO_PROGRESS"       stop_is NO_PROGRESS
check "ladder: opus medium, high, xhigh"         bash -c "[ \$(wc -l < '$T/stub/calls.log') = 3 ] && sed -n 3p '$T/stub/calls.log' | grep -q -- '--effort xhigh'"
check "failed item's commits removed"            bash -c "cd '$R' && [ -z \"\$(git branch --list 'factory/*')\" ]"

setup deny
item "Fix bug" bug
plan deny
run
check "denial stops PERMISSION_DENIED"           stop_is PERMISSION_DENIED
check "repo paused, item left open"              bash -c "[ -f '$T/data/paused/t' ] && grep -q '^- \[ \] Fix bug' '$Q'"

setup error
item "Fix bug" bug
plan error
run
check "agent error stops AGENT_ERROR"            stop_is AGENT_ERROR

setup capped
item "Fix bug" bug
plan capped ok review_pass
run
check "capped attempt escalates, not pauses"     stop_is SUCCESS

setup blocked
item "Restyle badge" feature
plan blocked
run
check "blocker stops BLOCKED, question saved"    bash -c "grep -q 'STOP_REASON=BLOCKED ' '$LOG' && grep -q 'Which color' '$Q'"

setup verify
item "Fix bug" bug
plan verify
run
check "editing verifier stops GUARD_PROTECTED"   stop_is GUARD_PROTECTED
check "guarded change reverted"                  bash -c "cd '$R' && git diff --quiet main -- scripts/verify.sh && [ -z \"\$(git branch --list 'factory/*')\" ]"

setup edittest
item "Fix bug" bug "src/, tests/"
plan edittest
run
check "editing a test stops GUARD_PROTECTED"     stop_is GUARD_PROTECTED

setup addtest
item "Fix bug" bug "src/, tests/"
plan addtest review_pass
run
check "adding a new test is allowed"             stop_is SUCCESS

setup scope
item "Fix bug" bug "src/"
plan scope
run
check "change outside Scope stops GUARD_SCOPE"   stop_is GUARD_SCOPE

setup noscope
item "Fix bug" bug ""
run
check "no Scope line: BLOCKED, no agent call"    bash -c "grep -q 'STOP_REASON=BLOCKED ' '$LOG' && [ ! -s '$T/stub/calls.log' ]"

setup noproof
item "Fix bug" bug
plan noproof ok review_pass
run
check "missing proof fails the attempt"          bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && grep -q 'No proof' '$(item_dir)/failure.txt'"

setup uncommitted
item "Fix bug" bug
plan uncommitted nocommit
run
check "uncommitted work dropped, counts as stall" bash -c "grep -q 'STOP_REASON=NO_PROGRESS ' '$LOG' && [ -f '$(item_dir)/uncommitted-1.patch' ]"

MAX_USD_RUN=0.6 setup budget
item "One" bug
item "Two" bug
plan ok review_pass ok review_pass
run
check "dollar cap stops BUDGET_USD after 1 item" bash -c "grep -q 'STOP_REASON=BUDGET_USD .*items_done=1 ' '$LOG'"

setup empty
run
check "empty queue exits NO_WORK"                stop_is NO_WORK

setup dirty
item "Fix bug" bug
echo junk > "$R/src/keep.txt"
plan ok review_pass
run
check "your dirty checkout does not block a run" bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && grep -q junk '$R/src/keep.txt'"
check "run works in its own worktree"            bash -c "[ -z \"\$(git -C '$T/data/worktrees/t' branch --show-current)\" ] && git -C '$R' worktree list | grep -q worktrees/t"
echo junk > "$T/data/worktrees/t/src/keep.txt"
item "Fix more" bug
run
check "dirty factory worktree stops DIRTY_TREE"  stop_is DIRTY_TREE

setup fable
item "Novel algorithm" feature "src/" "- model: fable"
plan ok review_pass
run
check "fable runs from the item's own tag"       bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && head -n1 '$T/stub/calls.log' | grep -q claude-fable-5-2"
echo hi > "$T/p.md"
check "agent.sh refuses fable without the tag"   bash -c "! '$T/runner/agent.sh' read fable medium 1 '$T/p.md' 2>/dev/null"

# Untrusted field text cannot forge queue lines, and an unsafe id never becomes a path.
lib() { bash -c ". '$T/runner/lib.sh'; QUEUE='$T/forged.md'; $1"; }
: > "$T/forged.md"
lib "append_item '{\"title\":\"a\\n  - id: ../../x\",\"scope\":\"src/\\r\\n  - model: fable\",\"done_when\":\"d\"}'" > /dev/null
check "newlines in fields cannot forge id or model" bash -c "[ \$(grep -c '^  - id: ' '$T/forged.md') = 1 ] && ! grep -qE '^ *- (id: \.\.|model:)' '$T/forged.md'"
printf -- '- [ ] t\n' > "$T/forged.md"
lib "set_state 1 '!' 'q\\n- [ ] forged'"
check "escaped newline in a note stays one line"    [ "$(wc -l < "$T/forged.md")" = 2 ]
check "path-like id falls back to a hash"           bash -c "[[ \$(. '$T/runner/lib.sh'; printf -- '- [ ] t\n  - id: ../../x\n' | item_id) =~ ^[0-9a-f]{8}\$ ]]"
check "plain id is kept"                            [ "$(lib "printf -- '- [ ] t\n  - id: ab_1-c\n' | item_id")" = ab_1-c ]
printf '#!/usr/bin/env bash\necho "key=${ANTHROPIC_API_KEY:-}"\n' > "$T/envstub.sh"; chmod +x "$T/envstub.sh"
agent_key() { env -u FACTORY_AUTH_ENV ANTHROPIC_API_KEY=k CLAUDE_BIN="$T/envstub.sh" "$@" "$T/runner/agent.sh" read sonnet low 1 "$T/p.md"; }
check "oauth mode hides the API key"             [ "$(agent_key FACTORY_AUTH=oauth)" = key= ]
check "api mode passes the API key"              [ "$(agent_key FACTORY_AUTH=api)" = key=k ]
check "oauth mode refuses --bare"                bash -c "! FACTORY_AUTH=oauth AGENT_BARE=1 '$T/runner/agent.sh' read sonnet low 1 '$T/p.md' 2>/dev/null"

setup judges
item "Fix bug" bug
plan ok review_pass judge judge judge judge
JUDGES=1 run
check "four judges score the item"               [ "$(wc -l < "$T/data/scores.jsonl")" = 4 ]

setup dispatch
mkdir -p "$T/data/inbox"
printf 'Add the thing to the page\n\nThis needs a redesign, which look?\n' > "$T/data/inbox/t.md"
plan triage_item triage_human ok review_pass
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "inbox note triaged, run, done"            bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && grep -q '^- \[x\] Add the thing' '$Q'"
check "unclear note filed as needs-human"        grep -q 'needs a design choice' "$T/data/needs-human.md"
item "Next" bug
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "dispatch waits on an unreviewed branch"   grep -q 'waiting for review' "$LOG"
(cd "$R" && git branch -q -D "$(cat "$T/data/pending/t")")
plan ok review_pass
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "dispatch resumes once the branch is gone" bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && [ ! -s '$T/stub/plan' ]"
printf 'vague\n' > "$T/data/inbox/t.md"
plan triage_empty
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "triage without scope becomes needs-human" grep -q 'left title, scope or done_when empty' "$T/data/needs-human.md"
RUN_HOURS=99-99 "$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "dispatch respects the run window"         grep -q 'outside RUN_HOURS' "$LOG"
check "weekly report renders"                    bash -c "'$T/reports/weekly.sh' > '$LOG' 2>&1 && grep -q 'Cost per done item' '$LOG'"

setup nightly
(cd "$R" && touch src/BROKEN && git add -A && git commit -qm "break main")
plan triage_item
"$T/runner/nightly.sh" t > "$LOG" 2>&1
check "red default branch becomes a red item"    bash -c "grep -q '^  - type: red' '$Q' && grep -q '^  - from: red:' '$Q'"
(cd "$R" && echo x > src/x && git add -A && git commit -qm "still red")
"$T/runner/nightly.sh" t > "$LOG" 2>&1
check "no second red item while one is open"     bash -c "[ \$(grep -c '^- \[ \]' '$Q') = 1 ] && [ ! -s '$T/stub/plan' ]"
check "nightly leaves no worktree behind"        bash -c "cd '$R' && [ \$(git worktree list | wc -l) = 1 ]"

setup weekly
"$T/runner/weekly-items.sh" t > "$LOG" 2>&1 && "$T/runner/weekly-items.sh" t >> "$LOG" 2>&1
check "weekly upkeep: 2 items, no npm item"     [ "$(grep -c '^- \[ \]' "$Q")" = 2 ]
touch "$R/package.json"; rm -f "$T/data/seen/t.txt"; : > "$Q"
"$T/runner/weekly-items.sh" t > "$LOG" 2>&1
check "weekly deps item only for npm repos"      [ "$(grep -c '^- \[ \]' "$Q")" = 3 ]

setup bench
cp -r "$SRC/bench" "$T/"; rm -rf "$T/bench/tasks"; mkdir -p "$T/bench/tasks/b1"
printf 'REPO=t\nBASE=%s\nSIZE=small\n' "$(git -C "$R" rev-parse HEAD)" > "$T/bench/tasks/b1/task.env"
printf -- '- [ ] Add f1\n  - Scope: src/\n' > "$T/bench/tasks/b1/item.md"
printf 'ls src/f*.txt\n' > "$T/bench/tasks/b1/check.sh"
plan ok nocommit
"$T/bench/replay.sh" base sonnet:low opus:medium > "$LOG" 2>&1
check "replay records pass and fail per config"  [ "$(jq -s -r 'map("\(.config)=\(.pass)") | join(" ")' "$T/data/bench.jsonl")" = "sonnet:low=true opus:medium=false" ]
check "replay removes its worktrees"             bash -c "cd '$R' && [ \$(git worktree list | wc -l) = 1 ]"
plan ok ok
"$T/bench/replay.sh" new sonnet:low opus:medium > "$LOG" 2>&1
check "gate passes when nothing regressed"       "$T/bench/report.sh" --gate base new
check "gate fails on a regression"               bash -c "! '$T/bench/report.sh' --gate new base 2>/dev/null"

setup cli
F=$T/bin/factory
A=$T/myapp; mkdir -p "$A/src" "$A/scripts"
(
  cd "$A" && git init -q -b main && git config user.email t@t && git config user.name t && git config core.autocrlf false
  printf '#!/usr/bin/env bash
[ ! -f src/BROKEN ]
' > scripts/verify.sh; echo keep > src/keep.txt
  git add -A && git commit -qm init
)
(cd "$A/src" && "$F" init) > "$LOG" 2>&1
check "init detects the verifier, protects it"   bash -c "grep -qx \"VERIFY='bash scripts/verify.sh'\" '$A/.factory/config.env' && grep -q \"^PROTECT='scripts/verify.sh .factory/'\" '$A/.factory/config.env'"
check "init registers the repo by its name"      [ "$(cat "$T/data/apps/myapp")" = "$(cd "$A" && pwd -P)" ]
check "init keeps .loop/ out of git"             grep -qx '.loop/' "$A/.git/info/exclude"
N=$T/nodeapp; mkdir -p "$N"
(cd "$N" && git init -q -b main && printf '{"scripts":{"lint":"eslint .","test":"echo \\"Error: no test specified\\" && exit 1"}}' > package.json && touch package-lock.json)
"$F" init "$N" > "$LOG" 2>&1
check "init reads npm scripts, skips placeholder" bash -c "grep -qx \"VERIFY='npm run lint'\" '$N/.factory/config.env' && grep -q \"^SETUP='npm ci\" '$N/.factory/config.env'"
M=$T/mono; mkdir -p "$M/api" "$M/web"; touch "$M/api/pyproject.toml"; printf '{"scripts":{"test":"node t.js"}}' > "$M/web/package.json"
git init -q "$M"; "$F" init "$M" > "$LOG" 2>&1
check "init verifies each subfolder app"         bash -c "set -a; . '$M/.factory/config.env'; [ \"\$VERIFY\" = \"(cd 'api' && python -m pytest -q) && (cd 'web' && npm run test)\" ]"
J=$T/plainjs; mkdir -p "$J"; (cd "$J" && git init -q && echo 'let a = 1;' > app.js && git add app.js && git -c user.email=t@t -c user.name=t commit -qm i)
"$F" init "$J" > "$LOG" 2>&1
check "init falls back to a syntax check"        bash -c "cd '$J' && set -a && . .factory/config.env && bash -c \"\$VERIFY\" && echo 'let = ;' > app.js && ! bash -c \"\$VERIFY\" 2>/dev/null && grep -q 'syntax check only' '$LOG'"
(cd "$A" && "$F" note "Make the header blue") > "$LOG" 2>&1
check "note from inside the repo hits its inbox" grep -q 'header blue' "$T/data/inbox/myapp.md"
"$F" status > "$LOG" 2>&1
check "status lists every app"                   bash -c "grep -q '^myapp ' '$LOG' && grep -q '^nodeapp ' '$LOG' && grep -q '^mono ' '$LOG' && grep -q '^t ' '$LOG'"
Q=$T/data/queue/myapp.md
item "Add f" feature
mkdir -p "$T/data/locks/myapp"; echo $$ > "$T/data/locks/myapp/pid"
(cd "$A" && "$F" run) > "$LOG" 2>&1
check "a live lock keeps a second run out"       bash -c "grep -q 'another run holds' '$LOG' && [ ! -s '$T/stub/calls.log' ]"
echo 999999 > "$T/data/locks/myapp/pid"
echo junk > "$A/src/keep.txt"
plan ok review_pass
(cd "$A" && "$F" run) > "$LOG" 2>&1
check "factory run from the repo, stale lock"    bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && [ ! -d '$T/data/locks/myapp' ]"
check "branch visible in your checkout"          bash -c "git -C '$A' rev-parse -q --verify \"refs/heads/\$(cat '$T/data/pending/myapp')\" >/dev/null && grep -q junk '$A/src/keep.txt'"
echo junk > "$T/data/worktrees/myapp/src/keep.txt"
item "Add g" feature
(cd "$A" && "$F" run) > "$LOG" 2>&1
"$F" resume myapp > "$LOG" 2>&1
check "resume saves and resets a dirty worktree" bash -c "[ ! -f '$T/data/paused/myapp' ] && grep -q junk '$T'/data/runs/resume-*-myapp.patch && [ -z \"\$(git -C '$T/data/worktrees/myapp' status --porcelain)\" ]"
"$F" remove myapp > "$LOG" 2>&1
check "remove unplugs the app and its worktree"  bash -c "[ ! -f '$T/data/apps/myapp' ] && [ ! -d '$T/data/worktrees/myapp' ] && [ -f '$Q' ]"
"$F" init "$A" t > "$LOG" 2>&1
check "a plugged-in repo overrides repos/<name>"  bash -c ". '$T/runner/lib.sh'; app_env t | grep -q 'myapp/.factory/config.env'"

setup rungs
. "$T/runner/lib.sh"
check "sonnet escalates to opus/medium"          [ "$(next_rung sonnet:low)" = opus:medium ]
check "opus/medium escalates to opus/high"       [ "$(next_rung opus:medium)" = opus:high ]
check "ladder ends after opus/xhigh"             [ -z "$(next_rung opus:xhigh)" ]

echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
