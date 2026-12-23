# README "Day to day": "Supervised start: `MAX_ITERS=1 factory run personalwebsite`, read every diff".
# Every config the factory writes or ships (factory init, repos/personalwebsite.env) sets MAX_ITERS=10.
setup supervised-iters
echo "MAX_ITERS=10" >> "$T/repos/t.env"
item "First" feature
item "Second" feature
item "Third" feature
plan ok review_pass ok review_pass ok review_pass
MAX_ITERS=1 "$T/bin/factory" run t > "$LOG" 2>&1
check "MAX_ITERS=1 factory run stops after one iteration" grep -q 'STOP_REASON=.* iterations=1 ' "$LOG"
check "MAX_ITERS=1 factory run leaves later items open"    bash -c "[ \"\$(grep -c '^- \[ \] ' '$Q')\" = 2 ]"
