setup dup-title-ten
# Ten items share a title (and id): each ticked item must keep its own item directory, diff and review.
for i in 1 2 3 4 5 6 7 8 9 10; do item "Fix typo" feature "src/"; done
plan ok review_pass ok review_pass ok review_pass ok review_pass ok review_pass ok review_pass ok review_pass ok review_pass ok review_pass ok review_pass
run
done_n=$(grep -c '^- \[x\] Fix typo' "$Q")
diffs=$(ls "$T"/data/runs/*/items/*/diff.patch 2>/dev/null | wc -l)
reviews=$(ls "$T"/data/runs/*/items/*/review.json 2>/dev/null | wc -l)
dirs=$(ls -d "$T"/data/runs/*/items/*/ 2>/dev/null | wc -l)
check "all ten items are done"                  [ "$done_n" -eq 10 ]
check "each done item keeps its own diff"       [ "$diffs" -eq "$done_n" ]
check "each done item keeps its own review"     [ "$reviews" -eq "$done_n" ]
check "ten distinct item directories exist"     [ "$dirs" -eq 10 ]
