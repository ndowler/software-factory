setup same-title-tick
# Two hand-written items share a title but differ in type and Scope. The bug ranks first, so the agent works on it;
# the feature item (docs/) is never worked on and must not be ticked done.
item "Fix typo" feature "docs/"
item "Fix typo" bug "src/"
plan ok review_pass
MAX_ITEMS=1 run
# state_of <type>: the checkbox of the item with this type line.
state_of() { awk -v t="$1" '/^- \[.\] / { h = substr($0, 4, 1) } $0 ~ "^ +- type: " t "$" { print h }' "$Q"; }
check "the feature item nobody worked on is not ticked done" test "$(state_of feature)" = " "
