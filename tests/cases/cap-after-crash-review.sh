setup cap-after-crash-review
# The impl attempt passes, then the host dies (SIGKILL) during the review call. The review budget was
# checkpointed first, so the next run under the daily cap must not give an agent more than cap - impl - review.
cat > "$T/stub/crash.sh" <<EOF
#!/usr/bin/env bash
prompt=\$(cat)
b=\$(printf '%s ' "\$@" | sed -n 's/.*--max-budget-usd \([0-9.]*\).*/\1/p' | head -n1)
echo "\$b" >> "$T/stub/budgets"
case "\$*" in
  *acceptEdits*)
    id=\$(sed -n 's/^## Item \([0-9a-f]*\).*/\1/p' <<<"\$prompt" | head -n1)
    echo change > src/f.txt
    mkdir -p ".loop/artifacts/\$id"; echo ok > ".loop/artifacts/\$id/verify.txt"
    git add -A && git commit -qm "\$id stub change" > /dev/null 2>&1
    printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[]}\n' ;;
  *dontAsk*)
    touch "$T/stub/killed"; kill -9 "\$(cat "$T/data/locks/t/pid")"; exit 137 ;;
esac
EOF
chmod +x "$T/stub/crash.sh"
export CLAUDE_BIN=$T/stub/crash.sh
echo "DAILY_USD_CAP=3" >> "$T/repos/t.env"
item "Fix bug" bug
timeout 50 "$T/runner/run.sh" t > "$LOG" 2>&1
sleep 2
check "first run got killed during the review call" [ -e "$T/stub/killed" ]
first=$(wc -l < "$T/stub/budgets")
timeout 50 "$T/runner/run.sh" t > "$T/out2.log" 2>&1
cat "$T/out2.log" >> "$LOG"; echo "budgets given: $(tr '\n' ' ' < "$T/stub/budgets")" >> "$LOG"
left=$(awk -v r="$(sed -n "${first}p" "$T/stub/budgets")" 'BEGIN { print 3 - 0.5 - r }')
over=$(sed -n "$((first + 1)),\$p" "$T/stub/budgets" | awk -v l="$left" '$1 > l + 0.0001' | head -n1)
check "after the crash no agent gets more than cap minus impl minus review" [ -z "$over" ]
