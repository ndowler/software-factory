setup interrupt-setup-orphan
# run.sh: "SETUP output (lockfiles, installs) is the factory's own; leaving it would pause the next run as DIRTY_TREE."
# factory init writes SETUP for a subfolder app as "(cd 'web' && npm install ...)": a subshell, so the install is a
# child of the bash that run.sh starts. A stop (TERM) during SETUP must stop the install too; otherwise it keeps
# writing (here: a new lockfile) into the factory worktree after the run ended, and the next run pauses DIRTY_TREE.
echo "SETUP='if [ ! -f \"$T/stub/once\" ]; then touch \"$T/stub/once\"; (sleep 3; echo lock > package-lock.json); fi'" >> "$T/repos/t.env"
item "Fix bug" bug
"$T/runner/run.sh" t > "$LOG" 2>&1 &
pid=$!
for _ in $(seq 100); do [ -f "$T/stub/once" ] && break; sleep 0.1; done
sleep 0.5
kill -TERM "$pid"
wait "$pid" 2>/dev/null
check "the stop is named INTERRUPTED" stop_is INTERRUPTED
# Give a leftover SETUP process time to write, then start the next run as dispatch would.
sleep 5
plan ok review_pass
run
check "the next run is not stopped DIRTY_TREE by the killed run's SETUP" bash -c "! grep -q 'STOP_REASON=DIRTY_TREE' '$LOG'"
check "the app is not paused" bash -c "[ ! -f '$T/data/paused/t' ]"
check "the next run works the item to done" grep -q '^- \[x\] Fix bug' "$Q"
