# A run is killed outright (power loss, forced restart: no trap runs) while its start-of-run SETUP (npm install)
# is still writing into the factory worktree, before any agent started. README: "If a run is killed outright
# (power loss, OOM), the next dispatch cuts its branch back to the last passed item". Nothing passed, so the next
# dispatch must start clean and work the open item, not stop on the dead run's SETUP output and pause the app.
setup killed-during-setup
# First run only: SETUP writes an untracked file (like a fresh package-lock.json), then the run dies with SIGKILL.
echo "SETUP='if [ ! -f \"$T/stub/killed\" ]; then touch \"$T/stub/killed\"; echo half > setup-out.txt; kill -9 \$(cat \"$T/data/locks/t/pid\"); fi'" >> "$T/repos/t.env"
item "Fix bug A" bug
"$T/runner/run.sh" t > "$LOG" 2>&1
sleep 1
check "the first run was killed during SETUP" [ -f "$T/stub/killed" ]
plan ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "the app is not paused by the killed run's SETUP leftovers" [ ! -f "$T/data/paused/t" ]
check "the open item is worked and done on the next dispatch" grep -q '^- \[x\] Fix bug A' "$Q"
