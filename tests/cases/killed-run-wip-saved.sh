# A run is killed outright (power loss, OOM killer, forced reboot: no trap runs) after item A passed, while item B's
# agent had committed part of its work and had more edits uncommitted. Every other way the factory drops an
# unfinished item keeps its work in a patch (abandoned.patch, failed.patch, uncommitted-N.patch), and
# `factory resume` promises "a dirty worktree is saved, then reset". Recovering the killed run may cut B off the
# branch, but B's work must stay recoverable from a saved file under $FACTORY_DATA, not be wiped.
setup killed-run-wip-saved
item "Fix bug A" bug
item "Fix bug B" bug
export REAL_STUB=$SRC/tests/stub-claude.sh
cat > "$T/stub/crash.sh" <<'EOF'
#!/usr/bin/env bash
n=$(( $(cat "$STUB_DIR/n" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$STUB_DIR/n"
if [ "$n" = 3 ]; then
  cat > /dev/null
  echo committed-part-of-b-7731 > src/half.txt; git add -A; git commit -qm "half-done B" > /dev/null 2>&1
  echo uncommitted-part-of-b-7732 > src/wip.txt
  kill -9 "$(cat "$STUB_DIR/runpid")"; exit 1
fi
exec bash "$REAL_STUB" "$@"
EOF
chmod +x "$T/stub/crash.sh"
plan ok review_pass
CLAUDE_BIN=$T/stub/crash.sh "$T/runner/run.sh" t > "$LOG" 2>&1 &
echo $! > "$T/stub/runpid"
wait "$(cat "$T/stub/runpid")" 2>/dev/null
sleep 1
check "item A passed and was ticked before the kill" grep -q '^- \[x\] Fix bug A' "$Q"
check "B's edits were in the worktree when the run died" grep -q uncommitted-part-of-b "$T/data/worktrees/t/src/wip.txt"
plan ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "the recovered branch waits for review" [ -s "$T/data/pending/t" ]
check "B's uncommitted work is saved in a file after recovery" grep -rq --exclude-dir=worktrees uncommitted-part-of-b-7732 "$T/data"
