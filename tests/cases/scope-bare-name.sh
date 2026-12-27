setup scope-bare-name
# prompts/ITEM_TEMPLATE.md: "Scope lists every path the item may change, including its test."
# README: a change "outside the item's `Scope:`, reverts the item and stops the run". A top-level file without
# a dot or slash (Makefile, Dockerfile, Procfile) listed on Scope is inside it.
(cd "$R" && printf 'test:\n\tbash scripts/verify.sh\n' > Makefile && git add -A && git commit -qm makefile)
cat > "$T/stub/claude.sh" <<EOF
#!/usr/bin/env bash
if [ "\$(head -n1 "\$STUB_DIR/plan")" = makefile ]; then
  echo "\$*" >> "\$STUB_DIR/calls.log"; sed -i 1d "\$STUB_DIR/plan"
  id=\$(sed -n 's/^## Item \([0-9a-f]*\).*/\1/p' | head -n1)
  printf 'lint:\n\ttrue\n' >> Makefile
  mkdir -p ".loop/artifacts/\$id"; echo ok > ".loop/artifacts/\$id/verify.txt"
  git add -A && git commit -qm "\$id makefile" > /dev/null 2>&1
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[],"session_id":"s1","result":"done"}\n'
  exit 0
fi
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/claude.sh"; export CLAUDE_BIN=$T/stub/claude.sh
item "Add a lint target to the Makefile" maintenance "Makefile"
plan makefile review_pass
run
check "a change to the Makefile named on Scope passes the scope guard" bash -c "! grep -q GUARD_SCOPE '$LOG'"
check "the item is done"                                               grep -q '^- \[x\] Add a lint target' "$Q"
