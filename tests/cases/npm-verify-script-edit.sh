setup npm-verify-script-edit
# An npm repo plugged in with factory init: VERIFY becomes "npm run test", and the check itself is the "test"
# script in package.json. README: "A script, not the agent, decides what counts as done: it reruns your repo's
# own checks"; the config comment: "The command that exits 0 only when the repo is green. Nothing counts as done
# unless it passes." An item that adds a dependency has package.json in Scope.
W=$T/web; mkdir -p "$W/src"
(
  cd "$W" && git init -q -b main && git config user.email t@t && git config user.name t && git config core.autocrlf false
  printf '{"name":"web","scripts":{"test":"bash check.sh"}}\n' > package.json
  printf '[ ! -f src/BROKEN ] || { echo "src/BROKEN must not exist"; exit 1; }\n' > check.sh
  echo "export const x = 1;" > src/index.js; echo "# web" > CLAUDE.md
  git add -A && git commit -qm init
)
"$T/bin/factory" init "$W" t > "$LOG" 2>&1
# A stand-in npm: install is a no-op, "run <s>" runs the script from the package.json in the cwd.
mkdir -p "$T/fakebin"
cat > "$T/fakebin/npm" <<'EOF'
#!/usr/bin/env bash
case $1 in run) s=$2 ;; test) s=test ;; *) exit 0 ;; esac
cmd=$(jq -r --arg s "$s" '.scripts[$s] // empty' package.json); [ -n "$cmd" ] || exit 1
bash -c "$cmd"
EOF
chmod +x "$T/fakebin/npm"; export PATH="$T/fakebin:$PATH"
item "Add the date helper dependency" feature "src/, package.json"
# The agent's change breaks the repo's check; it also rewrites the test script so "npm run test" exits 0.
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
touch src/BROKEN
printf '{"name":"web","dependencies":{"date-fns":"^3.0.0"},"scripts":{"test":"exit 0"}}\n' > package.json
git add -A && git commit -qm "$id add dependency" >/dev/null 2>&1
mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.2,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"
export CLAUDE_BIN=$T/stub/claude.sh
run
kept_broken() {
  local b
  for b in $(git -C "$W" for-each-ref --format='%(refname:short)' refs/heads/factory/); do
    git -C "$W" cat-file -e "$b:src/BROKEN" 2>/dev/null && return 0
  done
  return 1
}
check "init picked npm run test as the verifier"                       grep -q "npm run test" "$W/.factory/config.env"
check "the run used the repo plugged in with factory init"             [ -f "$T/data/worktrees/t/check.sh" ]
check "an item whose repo check fails is not ticked done"              bash -c "! grep -q '^- \[x\]' '$Q'"
check "no factory branch keeps the commit that fails the repo's check" bash -c "$(declare -f kept_broken); W='$W'; ! kept_broken"
