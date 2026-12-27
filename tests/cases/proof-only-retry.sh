setup proof-only-retry
# The first attempt commits working code but saves no proof. The retry only has to add the proof, so it has nothing to commit.
item "Fix bug" bug
plan noproof proofonly review_pass
run
check "a retry that only adds the proof passes the item"   grep -q '^- \[x\] Fix bug' "$Q"
check "it took the two attempts"                           [ "$(rows 'select(.kind == "item" and .attempts == 2)')" = 1 ]
