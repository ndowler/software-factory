setup scope-parens
# Scope written as prose with the path in parentheses: the only file changed is the one it names.
item "Fix the header" bug "the header component (src/f1.txt)"
plan ok review_pass
run
check "a change to the file named in (parentheses) passes the scope guard" bash -c "! grep -q 'STOP_REASON=GUARD_SCOPE ' '$LOG'"
check "the item is done"                                                    grep -q '^- \[x\] Fix the header' "$Q"
