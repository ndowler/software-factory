setup review-timeout-unticked
# The impl call is served normally; the review call hangs past AGENT_TIMEOUT, so timeout kills it:
# exit 124 and an empty review.json, as a real hung review CLI gives. Nobody looked at the diff.
cat > "$T/stub/hang.sh" <<EOF
#!/usr/bin/env bash
if [ -f "$T/stub/impl-done" ]; then exec sleep 30; fi
touch "$T/stub/impl-done"
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/hang.sh"
export CLAUDE_BIN=$T/stub/hang.sh AGENT_TIMEOUT=2s
item "Fix bug" bug
plan ok review_pass
run
check "an item whose review timed out is not ticked done" \
  bash -c "! grep -q '^- \[x\] Fix bug' '$Q'"
check "the run does not end SUCCESS when the review never answered" \
  bash -c "! grep -q 'STOP_REASON=SUCCESS ' '$LOG'"
