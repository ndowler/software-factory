# README "Day to day": "Supervised start: `MAX_ITERS=1 factory run personalwebsite`, read every diff, ten times,
# before cron." README "How a run decides": stop on SUCCESS when the work is done. A supervised run that finishes
# the only open item has done all the work: it must not report MAX_ITERS and pause the app, or cron never resumes.
setup supervised-last-item
item "Only" feature
plan ok review_pass
MAX_ITERS=1 "$T/bin/factory" run t > "$LOG" 2>&1
check "the item is done"                                 grep -q '^- \[x\] Only' "$Q"
check "empty queue after one iteration stops SUCCESS"    stop_is SUCCESS
check "a finished supervised run leaves the app unpaused" [ ! -f "$T/data/paused/t" ]
