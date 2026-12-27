setup queue-edit-midrun
item "Fix bug B" bug
# While the agent works, the person opens the queue (factory queue) and adds an item at the top.
export REAL_STUB=$SRC/tests/stub-claude.sh
cat > "$T/stub/person.sh" <<'EOF'
#!/usr/bin/env bash
q=$FACTORY_DATA/queue/t.md
if [ ! -f "$STUB_DIR/edited" ]; then
  touch "$STUB_DIR/edited"
  { printf -- '- [ ] Person item\n  - type: feature\n  - Scope: src/\n\n'; cat "$q"; } > "$q.new"
  cat "$q.new" > "$q"; rm -f "$q.new"
fi
exec bash "$REAL_STUB" "$@"
EOF
chmod +x "$T/stub/person.sh"
export CLAUDE_BIN=$T/stub/person.sh MAX_ITEMS=1
plan ok review_pass
run
unset MAX_ITEMS
check "the item that was worked on is ticked done" grep -q '^- \[x\] Fix bug B' "$Q"
check "the person's new item is left open"         grep -q '^- \[ \] Person item' "$Q"
