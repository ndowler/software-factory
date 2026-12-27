setup inbox-blank
mkdir -p "$T/data/inbox"
printf '\n\n' > "$T/data/inbox/t.md"
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "blank inbox is not put back" test ! -s "$T/data/inbox/t.md"
check "blank inbox makes at most one batch" test "$(ls "$T/data/inbox/processed" 2>/dev/null | wc -l)" -le 1
