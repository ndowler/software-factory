# README: "every run is logged with its cost and a named stop reason", and the weekly report lists "Stop reasons".
# A run killed outright (OOM killer, power loss: no trap runs) after item A passed leaves a branch that dispatch
# reports for review. Once dispatch has recovered it, runs.jsonl must hold a run row for that run with a named
# stop, so the operator's report does not silently drop a run whose work they are asked to review.
setup killed-run-stop-reason
item "Fix bug A" bug
item "Fix bug B" bug
export REAL_STUB=$SRC/tests/stub-claude.sh
cat > "$T/stub/crash.sh" <<'EOF'
#!/usr/bin/env bash
n=$(( $(cat "$STUB_DIR/n" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$STUB_DIR/n"
if [ "$n" = 3 ]; then cat > /dev/null; kill -9 "$(cat "$STUB_DIR/runpid")"; exit 1; fi
exec bash "$REAL_STUB" "$@"
EOF
chmod +x "$T/stub/crash.sh"
plan ok review_pass
CLAUDE_BIN=$T/stub/crash.sh "$T/runner/run.sh" t > "$LOG" 2>&1 &
echo $! > "$T/stub/runpid"
wait "$(cat "$T/stub/runpid")" 2>/dev/null
sleep 1
run1=$(ls "$T/data/runs" | head -n1)
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "dispatch reports the killed run's branch for review"  [ -s "$T/data/pending/t" ]
stops=$(jq -s -r --arg r "$run1" '[.[] | select(.kind == "run" and .run == $r and (.stop // "") != "")] | length' "$T/data/runs.jsonl")
check "runs.jsonl has a run row with a named stop for the killed run"  [ "$stops" = 1 ]
"$T/reports/weekly.sh" > "$T/weekly.out" 2>&1
cat "$T/weekly.out" >> "$LOG"
check "the weekly report's Stop reasons count the killed run"  bash -c "sed -n '/^## Stop reasons/,\$p' '$T/weekly.out' | grep -q '^- [A-Z_]*: 1\$'"
