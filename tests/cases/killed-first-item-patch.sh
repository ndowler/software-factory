# A run killed outright mid-first-item: its edits are saved to a patch and its branch is deleted.
setup killed-first-item-patch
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
dead=factory/$(basename "$(ls "$T"/data/inflight/*-t | head -1)")
plan ok review_pass
CLAUDE_BIN=$T/stub/crash.sh "$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "the killed item's work is saved to a patch" grep -q half "$T"/data/killed/*-t.patch
check "the killed run's branch is deleted" [ -z "$(git -C "$T/repo" branch --list "$dead")" ]
check "the app is not paused" [ ! -f "$T/data/paused/t" ]
check "the item is done" grep -q '^- \[x\] Fix bug A' "$Q"
