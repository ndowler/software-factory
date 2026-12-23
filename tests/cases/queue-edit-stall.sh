setup queue-edit-stall
item "Feature A" feature
item "Feature B" feature
# The person ticks Feature A during attempt 1 (no commit); B's attempts must not inherit A's stall count.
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
plan nocommit nocommit ok review_pass
run
unset MAX_ITEMS
id=$(echo "Feature B" | sha1sum | cut -c1-8)
check "Feature B is ticked done"          grep -q '^- \[x\] Feature B' "$Q"
check "the run did not stop NO_PROGRESS"  bash -c '! jq -e "select(.kind == \"run\" and .stop == \"NO_PROGRESS\")" "$1" >/dev/null' _ "$T/data/runs.jsonl"
check "Feature B done in 2 attempts"      [ "$(jq -s -r --arg id "$id" '.[] | select(.kind == "item" and .item == $id) | "\(.outcome) \(.attempts)"' "$T/data/runs.jsonl")" = "done 2" ]
