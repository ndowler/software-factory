setup uncommitted-new-files
item "Fix bug" bug
# The agent writes a brand-new file and forgets to commit it: run.sh promises "anything left uncommitted is saved and dropped".
plan uncommitted nocommit
run
p=$(item_dir)/uncommitted-1.patch
check "dropped new file is saved in uncommitted-1.patch" bash -c "[ -f '$p' ] && grep -q 'src/f1.txt' '$p'"
check "dropped new file is gone from the worktree"       [ ! -e "$T/data/worktrees/t/src/f1.txt" ]
