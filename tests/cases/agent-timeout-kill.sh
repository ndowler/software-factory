# DECISIONS.md: "Hitting the per-item budget, turn or clock cap escalates; other agent errors pause the repo."
# agent.sh runs the CLI under `timeout --kill-after=30s`. A hung CLI that does not exit on SIGTERM (stuck shutting
# down a tool child) is SIGKILLed 30s later, and timeout then exits 137, not 124. That is still the clock cap:
# the item must escalate to the next rung, not stop the run AGENT_ERROR and pause the app.
setup agent-timeout-kill
cat > "$T/stub/hang.sh" <<EOF
#!/usr/bin/env bash
if [ ! -f "$T/stub/hung" ]; then touch "$T/stub/hung"; trap '' TERM; sleep 60; exit 0; fi
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/hang.sh"
export CLAUDE_BIN=$T/stub/hang.sh AGENT_TIMEOUT=8s
item "Fix bug" bug
plan ok review_pass
run
check "a clock-capped agent that needed SIGKILL escalates and the run ends SUCCESS"  stop_is SUCCESS
check "a clock-capped agent that needed SIGKILL does not pause the app"              [ ! -f "$T/data/paused/t" ]
