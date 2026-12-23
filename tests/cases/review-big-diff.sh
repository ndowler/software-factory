# A diff over the 200 KB the reviewer is shown is cut, and the review still happens.
setup review-big-diff
cat > "$T/stub/big.sh" <<EOF2
#!/usr/bin/env bash
case "\$*" in *acceptEdits*) head -c 3000000 /dev/zero | tr '\0' 'x' | fold -w 80 > src/big.txt ;; esac
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF2
chmod +x "$T/stub/big.sh"; export CLAUDE_BIN=$T/stub/big.sh
item "Add a big file" bug; plan ok review_pass
run
check "a 3 MB diff is still reviewed"  grep -q 'review=pass' "$LOG"
