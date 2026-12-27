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
