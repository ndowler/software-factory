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
