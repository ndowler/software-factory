# `factory init` on an npm repo that commits no lockfile writes SETUP='npm install ...', and npm install writes a
# package-lock.json. The run leaves that untracked file in the factory worktree, so the next run stops DIRTY_TREE
# and pauses the app after every successful run. README: "Runs never touch your checkout"; the worktree is the
# factory's own, and a run the factory set up itself must not block the next one.
setup setup-leftover-pauses
F=$T/bin/factory
mkdir -p "$T/fakebin"
cat > "$T/fakebin/npm" <<'EOF'
#!/usr/bin/env bash
# Stand-in for npm: install writes node_modules/ and, like real npm, a package-lock.json when none exists.
case $1 in
  install|ci) mkdir -p node_modules; [ -f package-lock.json ] || echo '{"lockfileVersion":3}' > package-lock.json ;;
  *) exit 0 ;;
esac
EOF
chmod +x "$T/fakebin/npm"
export PATH="$T/fakebin:$PATH"
N=$T/npmapp; mkdir -p "$N/src"
(
  cd "$N" && git init -q -b main && git config user.email t@t && git config user.name t && git config core.autocrlf false
  printf '{"scripts":{"test":"node t.js"}}\n' > package.json; printf 'node_modules/\n' > .gitignore; echo keep > src/keep.txt
  git add -A && git commit -qm init
)
"$F" init "$N" > "$LOG" 2>&1
check "init chose npm install as SETUP" grep -q "^SETUP='npm install" "$N/.factory/config.env"
# The agent commits only its own change, as a careful agent would.
cat > "$T/stub/agent.sh" <<EOF
#!/usr/bin/env bash
p=\$(cat)
case " \$* " in
  *acceptEdits*)
    id=\$(sed -n 's/^## Item \([0-9a-f]*\).*/\1/p' <<<"\$p" | head -n1)
    echo "\$id" > "src/\$id.txt"; mkdir -p ".loop/artifacts/\$id"; echo ok > ".loop/artifacts/\$id/v.txt"
    git add src > /dev/null 2>&1; git commit -qm "\$id change" > /dev/null 2>&1
    printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[],"session_id":"s","result":"done"}\n' ;;
  *) printf '%s\n' "\$p" | exec "$SRC/tests/stub-claude.sh" "\$@" ;;
esac
EOF
chmod +x "$T/stub/agent.sh"
export CLAUDE_BIN=$T/stub/agent.sh
Q=$T/data/queue/npmapp.md
item "Add A" feature
plan review_pass
"$F" run npmapp > "$LOG" 2>&1
check "the first run passes its item" grep -q '^- \[x\] Add A' "$Q"
item "Add B" feature
plan review_pass
"$F" run npmapp >> "$LOG" 2>&1
check "the next run is not stopped by the first run's SETUP output" bash -c "! grep -q 'STOP_REASON=DIRTY_TREE' '$LOG' && [ ! -f '$T/data/paused/npmapp' ]"
check "the next run passes its item" grep -q '^- \[x\] Add B' "$Q"
