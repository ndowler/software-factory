setup agent-timeout
# The first call hangs past AGENT_TIMEOUT, so timeout kills it: exit 124 and no JSON at all, as a real hung CLI gives.
cat > "$T/stub/hang.sh" <<EOF
#!/usr/bin/env bash
if [ ! -f "$T/stub/hung" ]; then touch "$T/stub/hung"; exec sleep 30; fi
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/hang.sh"
export CLAUDE_BIN=$T/stub/hang.sh AGENT_TIMEOUT=8s
item "Fix bug" bug
plan ok review_pass
run
check "agent clock timeout escalates, not PERMISSION_DENIED" stop_is SUCCESS
check "agent clock timeout does not pause the app"           [ ! -f "$T/data/paused/t" ]
