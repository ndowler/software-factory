setup queue-edit-close
item "Feature A" feature
item "Feature B" feature
# The person ticks Feature A while attempt 1 runs; attempt 1 fails verify, so the run must drop A's work and move to B.
export REAL_STUB=$SRC/tests/stub-claude.sh
cat > "$T/stub/person.sh" <<'EOF'
#!/usr/bin/env bash
q=$FACTORY_DATA/queue/t.md
if [ ! -f "$STUB_DIR/edited" ]; then
  touch "$STUB_DIR/edited"
  sed 's/^- \[ \] Feature A/- [x] Feature A/' "$q" > "$q.new"
  cat "$q.new" > "$q"; rm -f "$q.new"
fi
exec bash "$REAL_STUB" "$@"
EOF
chmod +x "$T/stub/person.sh"
export CLAUDE_BIN=$T/stub/person.sh MAX_ITEMS=1
plan break ok review_pass
run
unset MAX_ITEMS
id=$(echo "Feature A" | sha1sum | cut -c1-8)
br=$(git -C "$T/data/worktrees/t" for-each-ref --format='%(refname)' 'refs/heads/factory/*' | head -n 1)
check "the abandoned item's work is not on the branch" bash -c '[ -n "$1" ] && ! git -C "$2" ls-tree -r --name-only "$1" | grep -q "^src/BROKEN$"' _ "$br" "$T/data/worktrees/t"
check "the next item is ticked done"                  grep -q '^- \[x\] Feature B' "$Q"
check "the abandoned item is recorded as aborted"     [ "$(jq -s -r --arg id "$id" '.[] | select(.kind == "item" and .item == $id) | .outcome' "$T/data/runs.jsonl")" = aborted ]
