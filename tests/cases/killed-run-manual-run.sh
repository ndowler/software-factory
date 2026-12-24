# Same kill as killed-run-branch, but the next start is `run.sh` itself (factory run), not dispatch.sh:
# it must keep the killed run's passed work on its branch and name that branch for review.
setup killed-run-manual-run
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
br=$(awk '{print $1}' "$T/data/active/t")
plan ok review_pass
"$T/runner/run.sh" t > "$LOG" 2>&1
check "the killed run's branch still exists with item A's work" git -C "$R" cat-file -e "$br:src/f1.txt"
check "B's half-done commit is not on the killed run's branch" bash -c "! git -C '$R' cat-file -e '$br:src/half.txt' 2>/dev/null"
check "the killed run's branch is still waiting for review after the manual run" grep -qx "$br" "$T/data/pending/t"
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "dispatch waits for its review" grep -q "waiting for review of" "$LOG"
