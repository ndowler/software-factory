setup scope-dot-slash
# prompts/ITEM_TEMPLATE.md: "Scope lists every path the item may change". "./src/" names the same folder as
# "src/"; the agent only adds a file under src/, so nothing it changed is outside Scope.
item "Add the thing" feature "./src/"
plan ok review_pass
run
check "a change under Scope: ./src/ does not stop GUARD_SCOPE" bash -c "! grep -q 'STOP_REASON=GUARD_SCOPE ' '$LOG'"
check "the item is done"                                       grep -q '^- \[x\] Add the thing' "$Q"
