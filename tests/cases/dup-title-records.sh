setup dup-title-records
# README: runs/<run-id>/items/<item>/ holds each item's "prompts, result JSON, verifier logs, diff, artifacts, review",
# and Day to day says to review "the run's artifacts first, the diff second". Two hand-written items share a title.
# However the factory treats the second one, every item it ticks done must keep its own diff and review on disk.
item "Fix typo" feature "src/"
item "Fix typo" feature "src/"
plan ok review_pass ok review_pass
run
done_n=$(grep -c '^- \[x\] Fix typo' "$Q")
diffs=$(ls "$T"/data/runs/*/items/*/diff.patch 2>/dev/null | wc -l)
reviews=$(ls "$T"/data/runs/*/items/*/review.json 2>/dev/null | wc -l)
check "at least one item is done"                       [ "$done_n" -ge 1 ]
check "each done item keeps its own diff and review"     [ "$diffs" -ge "$done_n" -a "$reviews" -ge "$done_n" ]
check "the first item's change is still in a saved diff" bash -c "grep -l 'src/f1.txt' '$T'/data/runs/*/items/*/diff.patch >/dev/null 2>&1"
