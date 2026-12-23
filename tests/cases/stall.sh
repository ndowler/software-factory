setup stall
item "Fix bug" bug
plan nocommit nocommit
run
check "two empty iterations stop NO_PROGRESS"    stop_is NO_PROGRESS
check "stalled item marked [!]"                  grep -q '^- \[!\] Fix bug' "$Q"
check "run with no commits leaves no branch"     bash -c "cd '$R' && [ -z \"\$(git branch --list 'factory/*')\" ]"
