# A run is killed outright (power loss, OOM killer, Windows forced restart: no trap runs) after item A passed
# and was ticked, while item B's agent had committed half its work. README: "The branch factory/<run-id> keeps
# only items that passed", and the dispatcher waits for review of a run's branch. On the next dispatch, A's
# ticked work must reach the branch the operator is told to review, without B's unverified commit.
setup killed-run-branch
item "Fix bug A" bug
item "Fix bug B" bug
export REAL_STUB=$SRC/tests/stub-claude.sh
cat > "$T/stub/crash.sh" <<'EOF'
#!/usr/bin/env bash
n=$(( $(cat "$STUB_DIR/n" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$STUB_DIR/n"
if [ "$n" = 3 ]; then
  cat > /dev/null
  echo half > src/half.txt; git add -A; git commit -qm "half-done B" > /dev/null 2>&1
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
plan ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
br=$(cat "$T/data/pending/t" 2>/dev/null)
check "the ticked item A's work is on the branch waiting for review" git -C "$R" cat-file -e "$br:src/f1.txt"
check "B's half-done commit is not on the branch waiting for review" bash -c "! git -C '$R' cat-file -e '$br:src/half.txt' 2>/dev/null"
