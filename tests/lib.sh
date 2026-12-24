# Helpers for tests/cases/*.sh, loaded by tests/test.sh. Each case runs in its own bash with its own temp folder.
#   setup <name>                a fresh factory copy in $T, a stub claude, and a tiny product repo in $R
#   item <title> <type> ...     queue an item;  plan <scenario ...>  what the stub does on each call
#   run                         one factory run, output in $LOG;  check "<promise>" <command ...>  one assertion
set -uo pipefail
# The suite is also the VERIFY of an improve.sh run, whose exported config must not leak into the runs under test.
unset "${!FACTORY_@}" MAX_ITERS MAX_ITEMS MAX_USD_RUN DAILY_USD_CAP VERIFY_TIMEOUT AGENT_TIMEOUT PUSH JUDGES RUN_HOURS \
  REPO_DIR BASE_BRANCH GH_REPO SETUP VERIFY PROOF NIGHTLY PROTECT PROTECT_EXISTING ALLOW_TOOLS NOTIFY_CMD AGENT_BARE "${!IMPROVE_@}"
SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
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
# improve_setup <name> <fixes|fails|silent>: a factory in git at $T/f with a planted defect, two lenses and a one-case suite.
improve_setup() {
  T=$TMP/$1; mkdir -p "$T/stub" "$T/f/tests/cases"; LOG=$T/out.log
  export FACTORY_DATA=$T/data STUB_DIR=$T/stub CLAUDE_BIN=$SRC/tests/stub-improve.sh
  mkdir -p "$T/data"; echo "$2" > "$T/stub/mode"
  cp -r "$SRC/bin" "$SRC/runner" "$SRC/prompts" "$SRC/schemas" "$SRC/judges" "$SRC/routing.json" "$SRC/README.md" "$T/f/"
  cp "$SRC"/tests/*.sh "$T/f/tests/"; echo 'check "suite works" true' > "$T/f/tests/cases/base.sh"
  printf 'one|first\ntwo|second\n' > "$T/f/prompts/lenses.txt"; echo x > "$T/f/runner/BUG"
  (cd "$T/f" && git init -q -b main && git config user.email t@t && git config user.name t && git config core.autocrlf false && git add -A && git commit -qm init)
}
