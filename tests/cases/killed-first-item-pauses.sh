# README: "If a run is killed outright (power loss, OOM), the next dispatch cuts its branch back to the last passed
# item and reports that branch for review." The likeliest moment for a reboot is during the first item's long agent
# call, before any item passed, with the agent's edits still uncommitted. The next dispatch must recover on its own
# and work the queue, not pause the app with DIRTY_TREE until the operator runs `factory resume`.
setup killed-first-item-pauses
item "Fix bug A" bug
export REAL_STUB=$SRC/tests/stub-claude.sh
cat > "$T/stub/crash.sh" <<'EOF'
#!/usr/bin/env bash
n=$(( $(cat "$STUB_DIR/n" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$STUB_DIR/n"
if [ "$n" = 1 ]; then
  cat > /dev/null
  echo wip > src/wip.txt
  kill -9 "$(cat "$STUB_DIR/runpid")"; exit 1
fi
exec bash "$REAL_STUB" "$@"
EOF
chmod +x "$T/stub/crash.sh"
export CLAUDE_BIN=$T/stub/crash.sh
"$T/runner/run.sh" t > "$LOG" 2>&1 &
echo $! > "$T/stub/runpid"
wait "$(cat "$T/stub/runpid")" 2>/dev/null
sleep 1
check "the run was killed before any item passed" grep -q '^- \[ \] Fix bug A' "$Q"
plan ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "the next dispatch does not pause the app" bash -c "[ ! -f '$T/data/paused/t' ]"
check "the next dispatch works the item to done" grep -q '^- \[x\] Fix bug A' "$Q"
