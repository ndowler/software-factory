setup weekly-deps-lockfile
# README: runner/weekly-items.sh makes "Weekly upkeep items: dependency bumps", and `factory init` supports
# npm/pnpm/yarn/bun repos. In a pnpm repo a dependency bump changes package.json and pnpm-lock.yaml, so the
# weekly bump item must be finishable there instead of failing the scope guard every week.
(cd "$R" && echo '{"name":"t","dependencies":{"left-pad":"^1.0.0"}}' > package.json &&
  printf "lockfileVersion: '9.0'\npackages:\n  left-pad@1.0.0: {}\n" > pnpm-lock.yaml && git add -A && git commit -qm pnpm)
cat > "$T/stub/claude.sh" <<EOF
#!/usr/bin/env bash
if [ "\$(head -n1 "\$STUB_DIR/plan")" = pnpmbump ]; then
  echo "\$*" >> "\$STUB_DIR/calls.log"; sed -i 1d "\$STUB_DIR/plan"
  id=\$(sed -n 's/^## Item \([0-9a-f]*\).*/\1/p' | head -n1)
  echo '{"name":"t","dependencies":{"left-pad":"^1.3.0"}}' > package.json
  printf "lockfileVersion: '9.0'\npackages:\n  left-pad@1.3.0: {}\n" > pnpm-lock.yaml
  mkdir -p ".loop/artifacts/\$id"; echo "pnpm outdated: none" > ".loop/artifacts/\$id/outdated.txt"
  git add -A && git commit -qm "\$id bump" > /dev/null 2>&1
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[],"session_id":"s1","result":"done"}\n'
  exit 0
fi
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/claude.sh"; export CLAUDE_BIN=$T/stub/claude.sh
"$T/runner/weekly-items.sh" t > "$LOG" 2>&1
check "the weekly dependency item is queued" grep -q '^- \[ \] Bump outdated dependencies' "$Q"
plan pnpmbump review_pass
MAX_ITEMS=1 "$T/runner/run.sh" t >> "$LOG" 2>&1
check "the pnpm bump passes the scope guard" bash -c "! grep -q GUARD_SCOPE '$LOG'"
check "the dependency item is done"          grep -q '^- \[x\] Bump outdated dependencies' "$Q"
