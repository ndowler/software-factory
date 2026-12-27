# README: "The branch `factory/<run-id>` keeps only items that passed" and "Work lands on a branch for you to review".
# A run passes its item and is finishing: it detaches the worktree and cleans SETUP output (deleting a big
# node_modules takes seconds). The operator presses Ctrl-C then, or the container is stopped (TERM). The stop must
# not throw away the branch that holds the passed item: it must still exist and be the branch waiting for review.
setup stop-during-finish
REAL_GIT=$(command -v git)
mkdir -p "$T/fakebin"
# Stands in for a slow `git clean` of node_modules at the end of the run: the TERM arrives while it runs.
cat > "$T/fakebin/git" <<EOF
#!/usr/bin/env bash
if [ "\$*" = "clean -fdxq -e .loop/" ] && [ ! -f "$T/stub/termed" ] && ! "$REAL_GIT" symbolic-ref -q HEAD >/dev/null 2>&1; then
  touch "$T/stub/termed"; kill -TERM \$PPID; sleep 1
fi
exec "$REAL_GIT" "\$@"
EOF
chmod +x "$T/fakebin/git"
export PATH="$T/fakebin:$PATH"
item "First" bug
plan ok review_pass
run
check "the stop arrived while the run was finishing" [ -f "$T/stub/termed" ]
check "the item passed" grep -q '^- \[x\] First' "$Q"
check "the passed item's branch still exists for review" bash -c '
  br=$(head -n1 "$1" 2>/dev/null); [ -n "$br" ] && git -C "$2" rev-parse -q --verify "refs/heads/$br" > /dev/null' _ "$T/data/pending/t" "$R"
