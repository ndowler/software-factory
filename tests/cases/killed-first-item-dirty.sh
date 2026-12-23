# A run is killed outright (power loss, a forced Windows Update restart: no trap runs) while the agent of its
# first item is mid-edit, with files written but not committed. README: "If a run is killed outright (power loss,
# OOM), the next dispatch cuts its branch back to the last passed item". No item passed, so the next dispatch
# must start clean and work the still-open item, not stop on the dead run's leftovers and pause the app.
setup killed-first-item-dirty
item "Fix bug A" bug
export REAL_STUB=$SRC/tests/stub-claude.sh
cat > "$T/stub/crash.sh" <<'EOF'
#!/usr/bin/env bash
n=$(( $(cat "$STUB_DIR/n" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$STUB_DIR/n"
if [ "$n" = 1 ]; then
  cat > /dev/null
  echo half > src/half.txt
  kill -9 "$(cat "$STUB_DIR/runpid")"; exit 1
fi
exec bash "$REAL_STUB" "$@"
EOF
chmod +x "$T/stub/crash.sh"
CLAUDE_BIN=$T/stub/crash.sh "$T/runner/run.sh" t > "$LOG" 2>&1 &
echo $! > "$T/stub/runpid"
wait "$(cat "$T/stub/runpid")" 2>/dev/null
sleep 1
plan ok review_pass
CLAUDE_BIN=$T/stub/crash.sh "$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "the app is not paused by the killed run's leftovers" [ ! -f "$T/data/paused/t" ]
check "the open item is worked and done on the next dispatch" grep -q '^- \[x\] Fix bug A' "$Q"
