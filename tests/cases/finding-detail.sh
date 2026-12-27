setup finding-detail
# The review schema requires a "detail" for each finding (what is wrong and why), and REVIEW.md says each finding
# becomes a work order for a fresh agent. The agent that fixes the finding must get that explanation, not only
# the title, or the review's paid-for diagnosis is thrown away.
item "Add feature A" feature
plan ok review_fail ok review_pass
run
check "finding item was queued and worked"     grep -q '^- \[x\] Handle the empty case' "$Q"
p=$(grep -l '^- \[ \] Handle the empty case' "$T"/data/runs/*/items/*/prompt-1.md 2>/dev/null | head -n1)
check "finding's agent prompt found"            [ -n "$p" ]
check "finding's agent is told the reviewer's detail" grep -q 'empty input crashes' "${p:-/dev/null}"
