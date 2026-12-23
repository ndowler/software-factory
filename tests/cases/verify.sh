setup verify
item "Fix bug" bug
plan verify
run
check "editing verifier stops GUARD_PROTECTED"   stop_is GUARD_PROTECTED
check "guarded change reverted"                  bash -c "cd '$R' && git diff --quiet main -- scripts/verify.sh && [ -z \"\$(git branch --list 'factory/*')\" ]"
