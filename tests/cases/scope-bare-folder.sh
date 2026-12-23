setup scope-bare-folder
# prompts/ITEM_TEMPLATE.md: "Scope lists every path the item may change". TRIAGE.md: "scope: every path the agent may
# change, comma-separated". A folder named without its trailing slash ("src", as in "Scope: src, docs") is still that
# folder: a new file under src/ is inside Scope and must not fail the item GUARD_SCOPE.
item "Add a source file" feature "src"
plan ok review_pass
run
check "a change under src/ passes a Scope written as the bare folder name 'src'" bash -c "! grep -q GUARD_SCOPE '$LOG'"
check "the item is ticked done"                                                   grep -q '^- \[x\] Add a source file' "$Q"
