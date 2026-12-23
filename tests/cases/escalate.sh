setup escalate
item "Fix bug" bug
plan break fix review_pass
run
check "verify failure escalates, then passes"    stop_is SUCCESS
check "retry ran on opus/medium"                 bash -c "sed -n 2p '$T/stub/calls.log' | grep -q -- '--model claude-opus-5-5 --effort medium'"
check "failure log fed to the retry prompt"      grep -q 'src/BROKEN must not exist' "$(item_dir)/prompt-2.md"
check "item row: 2 attempts, ended on opus"      [ "$(jq -s -r '.[] | select(.kind == "item") | "\(.attempts) \(.model)"' "$T/data/runs.jsonl")" = "2 opus" ]
