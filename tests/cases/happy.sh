setup happy
item "Add feature A" feature
item "Fix bug B" bug
plan ok review_pass ok review_fail ok review_pass
run
check "happy path ends SUCCESS"                  stop_is SUCCESS
check "bug ranks ahead of feature"               bash -c "grep -m1 '^=== \[1\]' '$LOG' | grep -q 'Fix bug B'"
check "first call routed sonnet/medium"          bash -c "head -n1 '$T/stub/calls.log' | grep -q -- '--model claude-sonnet-5-5 --effort medium'"
check "review finding queued and done"           grep -q '^- \[x\] Handle the empty case' "$Q"
check "three done item rows"                     [ "$(rows 'select(.kind == "item" and .outcome == "done")')" = 3 ]
check "verification spend recorded"              [ "$(jq -s '[.[] | select(.kind == "item") | .verify_cost_usd] | add * 100 | round' "$T/data/runs.jsonl")" = 90 ]
check "branch kept with 3 commits, back on main" bash -c "cd '$R' && [ \$(git rev-list --count main..\$(cat '$T/data/pending/t')) = 3 ] && [ \$(git branch --show-current) = main ]"
check "agents load no personal plugins or MCP"     bash -c "head -n1 '$T/stub/calls.log' | grep -q -- '--setting-sources project --strict-mcp-config'"
