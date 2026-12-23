setup interrupt-review-cost
# The run is killed while the review agent works: the run must stop INTERRUPTED promptly and the review agent must die too.
cat > "$T/stub/role.sh" <<EOF
#!/usr/bin/env bash
prompt=\$(cat)
case "\$*" in
  *acceptEdits*)
    id=\$(sed -n 's/^## Item \([0-9a-f]*\).*/\1/p' <<<"\$prompt" | head -n1)
    echo change > src/f.txt
    mkdir -p ".loop/artifacts/\$id"; echo ok > ".loop/artifacts/\$id/verify.txt"
    git add -A && git commit -qm "\$id stub change" > /dev/null 2>&1
    printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[]}\n' ;;
  *dontAsk*)
    echo \$\$ > "$T/stub/review.pid"
    sleep 25
    printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[]}\n' ;;
esac
EOF
chmod +x "$T/stub/role.sh"
export CLAUDE_BIN=$T/stub/role.sh
item "Fix bug" bug
"$T/runner/run.sh" t > "$LOG" 2>&1 &
pid=$!
for _ in $(seq 100); do [ -f "$T/stub/review.pid" ] && break; sleep 0.2; done
kill -TERM "$pid"
wait "$pid" 2>/dev/null
check "a review stopped mid-call is charged to the item"  [ "$(rows 'select(.kind == "item" and .verify_cost_usd > 0)')" = 1 ]
check "and to the run"                                    [ "$(rows 'select(.kind == "run" and .cost_usd > 0.5)')" = 1 ]
