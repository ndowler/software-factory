# A stop or a hard kill that lands just after an item is ticked must not lose the commit behind the tick.
real_rm=$(command -v rm)
for sig in TERM KILL; do
  setup stop-at-tick-$sig
  # set_state calls rm right after it writes the queue: the first rm that sees the tick sends the signal to run.sh.
  mkdir -p "$T/shim"
  cat > "$T/shim/rm" <<EOF
#!/usr/bin/env bash
if [ ! -f "$T/stub/sent" ] && grep -q '^- \[x\]' "$Q" 2>/dev/null; then
  touch "$T/stub/sent"; kill -$sig "\$(cat "$T/data/locks/t/pid")"
fi
exec "$real_rm" "\$@"
EOF
  chmod +x "$T/shim/rm"
  item "Fix bug" bug
  plan ok review_pass
  PATH="$T/shim:$PATH" "$T/runner/run.sh" t > "$LOG" 2>&1
  sleep 1
  check "$sig: the signal came right after the tick" bash -c "[ -f '$T/stub/sent' ] && grep -q '^- \[x\] Fix bug' '$Q'"
  "$T/runner/dispatch.sh" t >> "$LOG" 2>&1
  br=$(head -n1 "$T/data/pending/t" 2>/dev/null)
  check "$sig: the ticked item's commit waits for review" git -C "$R" cat-file -e "${br:-none}:src/f1.txt"
done
