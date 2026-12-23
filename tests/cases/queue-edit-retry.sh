setup queue-edit-retry
item "Feature A" feature
# The person puts a higher-ranked bug at the top of the queue while attempt 1 runs.
export REAL_STUB=$SRC/tests/stub-claude.sh
cat > "$T/stub/person.sh" <<'EOF'
#!/usr/bin/env bash
q=$FACTORY_DATA/queue/t.md
if [ ! -f "$STUB_DIR/edited" ]; then
  touch "$STUB_DIR/edited"
  { printf -- '- [ ] Bug P\n  - type: bug\n  - Scope: src/\n\n'; cat "$q"; } > "$q.new"
  cat "$q.new" > "$q"; rm -f "$q.new"
fi
exec bash "$REAL_STUB" "$@"
EOF
chmod +x "$T/stub/person.sh"
export CLAUDE_BIN=$T/stub/person.sh MAX_ITEMS=1
plan break fix review_pass
run
unset MAX_ITEMS
id=$(echo "Feature A" | sha1sum | cut -c1-8)
check "the retried item is ticked done"            grep -q '^- \[x\] Feature A' "$Q"
check "the person's new bug is left open"          grep -q '^- \[ \] Bug P' "$Q"
check "attempt 2 is still Feature A, not Bug P"    grep -q "^=== \[2\] $id " "$LOG"
