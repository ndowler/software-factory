setup interrupt-agent
# The operator stops a run (Ctrl-C, or kill from a service manager) while the agent is working. run.sh promises
# "Ctrl-C or kill: drop the unfinished item and stop like any other named failure", so the run must stop
# INTERRUPTED promptly and the agent must not keep working (and billing) after the stop.
cat > "$T/stub/slow.sh" <<EOF
#!/usr/bin/env bash
cat > /dev/null
echo \$\$ > "$T/stub/agent.pid"
sleep 25
echo late > "$T/stub/agent-finished"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[]}\n'
EOF
chmod +x "$T/stub/slow.sh"
export CLAUDE_BIN=$T/stub/slow.sh
item "Fix bug" bug
"$T/runner/run.sh" t > "$LOG" 2>&1 &
pid=$!
for _ in $(seq 50); do [ -f "$T/stub/agent.pid" ] && break; sleep 0.2; done
kill -TERM "$pid"
for _ in $(seq 16); do kill -0 "$pid" 2>/dev/null || break; sleep 0.5; done
stopped=0; kill -0 "$pid" 2>/dev/null || stopped=1
check "kill during the agent call stops the run within 8s" [ "$stopped" = 1 ]
check "the stop is named INTERRUPTED"                       stop_is INTERRUPTED
sleep 1
apid=$(cat "$T/stub/agent.pid" 2>/dev/null)
alive=0; [ -n "$apid" ] && kill -0 "$apid" 2>/dev/null && alive=1
check "the agent does not keep running after the stop"      [ "$alive" = 0 ]
# Clean up whatever is still running so the case leaves nothing behind.
[ -n "$apid" ] && kill "$apid" 2>/dev/null
pkill -f "$T/stub/slow.sh" 2>/dev/null
wait "$pid" 2>/dev/null
true
