setup dirty
item "Fix bug" bug
echo junk > "$R/src/keep.txt"
plan ok review_pass
run
check "your dirty checkout does not block a run" bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && grep -q junk '$R/src/keep.txt'"
check "run works in its own worktree"            bash -c "[ -z \"\$(git -C '$T/data/worktrees/t' branch --show-current)\" ] && git -C '$R' worktree list | grep -q worktrees/t"
echo junk > "$T/data/worktrees/t/src/keep.txt"
item "Fix more" bug
run
check "dirty factory worktree stops DIRTY_TREE"  stop_is DIRTY_TREE
