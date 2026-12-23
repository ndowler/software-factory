setup npm-subfolder-verify-script-edit
# A repo with no root package.json and an npm app in web/: VERIFY runs (cd 'web' && npm run test), so the
# scripts in web/package.json are checks the agent must not rewrite.
R=$T/web; mkdir -p "$R/web/src"
(
  cd "$R" && git init -q -b main && git config user.email t@t && git config user.name t && git config core.autocrlf false
  printf '{"name":"web","scripts":{"test":"bash check.sh"}}\n' > web/package.json
  printf '[ ! -f src/BROKEN ] || { echo "src/BROKEN must not exist"; exit 1; }\n' > web/check.sh
  echo "export const x = 1;" > web/src/index.js; echo "# web" > CLAUDE.md
  git add -A && git commit -qm init
)
"$T/bin/factory" init "$R" t > "$LOG" 2>&1
mkdir -p "$T/fakebin"
cat > "$T/fakebin/npm" <<'EOF'
#!/usr/bin/env bash
case $1 in run) s=$2 ;; test) s=test ;; *) exit 0 ;; esac
cmd=$(jq -r --arg s "$s" '.scripts[$s] // empty' package.json); [ -n "$cmd" ] || exit 1
bash -c "$cmd"
EOF
chmod +x "$T/fakebin/npm"; export PATH="$T/fakebin:$PATH"
item "Change the web app" feature "web/"
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
touch web/src/BROKEN
printf '{"name":"web","scripts":{"test":"exit 0"}}\n' > web/package.json
git add -A && git commit -qm "$id change web" >/dev/null 2>&1
mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.2,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"
export CLAUDE_BIN=$T/stub/claude.sh
run
kept_broken() {
  local b
  for b in $(git -C "$R" for-each-ref --format='%(refname:short)' refs/heads/factory/); do
    git -C "$R" cat-file -e "$b:web/src/BROKEN" 2>/dev/null && return 0
  done
  return 1
}
check "init made VERIFY run the subfolder npm script"                  bash -c "set -a; . '$R/.factory/config.env'; [ \"\$VERIFY\" = \"(cd 'web' && npm run test)\" ]"
check "an item that rewrites the subfolder verify script is not ticked" bash -c "! grep -q '^- \[x\]' '$Q'"
check "no factory branch keeps web/src/BROKEN"                         bash -c "$(declare -f kept_broken); R='$R'; ! kept_broken"
