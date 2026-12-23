# bench/replay.sh promises to "record pass or fail and cost to bench.jsonl" for every task and config, and
# report.sh --gate guards improve PRs. A config whose agent hits the wall-clock timeout (the CLI is killed and
# prints nothing) must still get a failing row, or the gate cannot see that the new config stopped finishing tasks.
setup bench-timeout
cp -r "$SRC/bench" "$T/"; rm -rf "$T/bench/tasks"; mkdir -p "$T/bench/tasks/b1"
printf 'REPO=t\nBASE=%s\nSIZE=small\n' "$(git -C "$R" rev-parse HEAD)" > "$T/bench/tasks/b1/task.env"
printf -- '- [ ] Add f1\n  - Scope: src/\n' > "$T/bench/tasks/b1/item.md"
printf 'ls src/f*.txt\n' > "$T/bench/tasks/b1/check.sh"
plan ok
"$T/bench/replay.sh" base sonnet:low > "$LOG" 2>&1
# The new config's agent hangs past AGENT_TIMEOUT and is killed before printing its JSON result.
printf '#!/usr/bin/env bash\ncat > /dev/null\nsleep 20\n' > "$T/stub/hang.sh"; chmod +x "$T/stub/hang.sh"
CLAUDE_BIN=$T/stub/hang.sh AGENT_TIMEOUT=2s "$T/bench/replay.sh" new sonnet:low >> "$LOG" 2>&1
check "the timed-out config is recorded as a fail" \
  [ "$(jq -s -r 'map(select(.label == "new")) | map("\(.config)=\(.pass)") | join(" ")' "$T/data/bench.jsonl")" = "sonnet:low=false" ]
check "the gate reports the regression to a config that now times out" bash -c "! '$T/bench/report.sh' --gate base new 2>/dev/null"
