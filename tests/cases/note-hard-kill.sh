# bin/factory note: "Noted for $a. Triage runs on the next dispatch". A dispatch is killed outright (power loss,
# OOM, Task Scheduler ending the task: SIGKILL, no trap runs) while it triages the first of two notes. README
# treats a run killed outright as something the next dispatch recovers; notes must not vanish either: the next
# dispatch still has to turn both into queue items.
setup note-hard-kill
"$T/bin/factory" note -a t "Add the thing to the page" > "$LOG" 2>&1
"$T/bin/factory" note -a t "Add the other thing to the footer" >> "$LOG" 2>&1
# A branch awaiting review: dispatch does intake, then waits instead of starting a run.
(cd "$R" && git branch -q factory/hold)
mkdir -p "$T/data/pending"; echo factory/hold > "$T/data/pending/t"
plan triage_item triage_item triage_item triage_item
export REAL_STUB=$SRC/tests/stub-claude.sh
cat > "$T/stub/kill.sh" <<'EOF'
#!/usr/bin/env bash
if [ ! -f "$STUB_DIR/kill-sent" ]; then
  touch "$STUB_DIR/kill-sent"
  for _ in $(seq 50); do [ -s "$STUB_DIR/pgid" ] && break; sleep 0.2; done
  kill -KILL -- "-$(cat "$STUB_DIR/pgid")" 2>/dev/null
  sleep 1
  touch "$STUB_DIR/kill-done"; exit 137
fi
exec bash "$REAL_STUB" "$@"
EOF
chmod +x "$T/stub/kill.sh"
set -m
CLAUDE_BIN=$T/stub/kill.sh "$T/runner/dispatch.sh" t >> "$LOG" 2>&1 &
pid=$!
echo "$pid" > "$T/stub/pgid"
wait "$pid" 2>/dev/null
set +m
for _ in $(seq 100); do [ -f "$T/stub/kill-done" ] && break; sleep 0.2; done
check "the dispatch was really killed during triage" [ -f "$T/stub/kill-sent" ]
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "both notes reach the queue after a dispatch killed outright during triage" \
  [ "$(grep -c '^- \[ \] Add the thing' "$Q")" = 2 ]
