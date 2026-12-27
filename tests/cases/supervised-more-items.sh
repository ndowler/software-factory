# README "Day to day": "Supervised start: `MAX_ITERS=1 factory run personalwebsite`, read every diff, ten times,
# before cron." A real queue has more than one open item. A supervised iteration whose item passed has broken
# nothing: it must not pause the app (and notify "paused ... Fix, then: factory resume"), or the cron installed
# after the ten supervised runs finds the app paused and dispatches nothing.
setup supervised-more-items
item "First" feature
item "Second" feature
plan ok review_pass
MAX_ITERS=1 "$T/bin/factory" run t > "$LOG" 2>&1
check "the supervised iteration finished its item"       grep -q '^- \[x\] First' "$Q"
check "a passed supervised iteration leaves the app unpaused" [ ! -f "$T/data/paused/t" ]
plan ok review_pass
(cd "$R" && git branch -q -D "$(cat "$T/data/pending/t")")
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "the next scheduled dispatch works the queue"      grep -q '^- \[x\] Second' "$Q"
