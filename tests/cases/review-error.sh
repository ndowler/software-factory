setup review-error
item "Fix bug" bug; plan ok error
run
check "a failed review call stops the run by name"        stop_is AGENT_ERROR
check "an item nobody reviewed stays open"                grep -q '^- \[ \] Fix bug' "$Q"
check "its work is saved, not lost"                       grep -q 'src/f1.txt' "$(item_dir)/abandoned.patch"
check "the failed review is still charged"                [ "$(rows 'select(.kind == "run" and .cost_usd == 0.6)')" = 1 ]
