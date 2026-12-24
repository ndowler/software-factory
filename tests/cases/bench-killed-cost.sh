# bench/replay.sh promises to "record pass or fail and cost to bench.jsonl", and report.sh shows mean cost per
# config. A config whose agent is killed at the wall-clock timeout spent money (up to BENCH_BUDGET) but printed no
# JSON. Elsewhere the factory charges such a call its whole budget so costs cannot fail open; the bench row must
# not say it cost nothing, or a config that keeps timing out looks like the cheapest one.
setup bench-killed-cost
cp -r "$SRC/bench" "$T/"; rm -rf "$T/bench/tasks"; mkdir -p "$T/bench/tasks/b1"
printf 'REPO=t\nBASE=%s\nSIZE=small\n' "$(git -C "$R" rev-parse HEAD)" > "$T/bench/tasks/b1/task.env"
printf -- '- [ ] Add f1\n  - Scope: src/\n' > "$T/bench/tasks/b1/item.md"
printf 'ls src/f*.txt\n' > "$T/bench/tasks/b1/check.sh"
# The agent hangs past AGENT_TIMEOUT and is killed before printing its result.
printf '#!/usr/bin/env bash\ncat > /dev/null\nsleep 20\n' > "$T/stub/hang.sh"; chmod +x "$T/stub/hang.sh"
CLAUDE_BIN=$T/stub/hang.sh AGENT_TIMEOUT=8s BENCH_BUDGET=3 "$T/bench/replay.sh" new opus:high > "$LOG" 2>&1
cost=$(jq -s -r 'map(select(.label == "new")) | .[0].cost_usd // "none"' "$T/data/bench.jsonl" 2>/dev/null)
check "a killed config's bench row is charged for its spend, not \$0 (cost_usd=$cost)" \
  awk -v c="$cost" 'BEGIN { exit !(c + 0 > 0) }'
