setup ladder
item "Hard thing" feature "src/" "- model: opus"
plan break stillbroken stillbroken
run
check "exhausted ladder stops NO_PROGRESS"       stop_is NO_PROGRESS
check "ladder: opus medium, high, xhigh"         bash -c "[ \$(wc -l < '$T/stub/calls.log') = 3 ] && sed -n 3p '$T/stub/calls.log' | grep -q -- '--effort xhigh'"
check "failed item's commits removed"            bash -c "cd '$R' && [ -z \"\$(git branch --list 'factory/*')\" ]"
