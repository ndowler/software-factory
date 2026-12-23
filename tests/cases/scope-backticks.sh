setup scope-backticks
# The queue is a Markdown file and paths in Markdown are written as code: `src/`. ITEM_TEMPLATE.md: "Scope lists
# every path the item may change". The agent only changes src/, which the Scope line lists.
item "Add the footer" feature '`src/`, `tests/footer.test.ts`'
plan ok review_pass
run
check "a change under a Scope path in backticks is not outside Scope"  bash -c "! grep -q 'STOP_REASON=GUARD_SCOPE ' '$LOG'"
check "the item is done"                                             grep -q '^- \[x\] Add the footer' "$Q"
