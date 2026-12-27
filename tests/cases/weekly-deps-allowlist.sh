# README: `factory init` plugs an npm repo in and writes its allowlist; runner/weekly-items.sh queues the weekly
# "dependency bumps" item, whose Context says "Run npm outdated; take minor and patch updates only". PROMPT.md:
# "A denied command stops the whole run." The CLI denies any Bash command no --allowedTools rule matches
# (DECISIONS: live probe 1 stopped PERMISSION_DENIED that way). The factory's own weekly item must be doable with
# the allowlist the factory itself writes, instead of pausing the app every Saturday.
setup weekly-deps-allowlist
A=$T/app; mkdir -p "$A/scripts"
(
  cd "$A" && git init -q -b main && git config user.email t@t && git config user.name t && git config core.autocrlf false
  echo '{"name":"app","version":"1.0.0","dependencies":{"left-pad":"^1.0.0"},"scripts":{"test":"bash scripts/verify.sh"}}' > package.json
  echo '{"name":"app","lockfileVersion":3,"packages":{"node_modules/left-pad":{"version":"1.0.0"}}}' > package-lock.json
  printf '#!/usr/bin/env bash\nexit 0\n' > scripts/verify.sh; echo "# app" > CLAUDE.md
  git add -A && git commit -qm init
)
"$T/bin/factory" init "$A" app > "$LOG" 2>&1
# No network installs in a test, and one item per run.
printf "SETUP=''\nMAX_ITEMS=1\n" >> "$A/.factory/config.env"
"$T/runner/weekly-items.sh" app >> "$LOG" 2>&1
QA=$T/data/queue/app.md
check "the weekly dependency item is queued" grep -q '^- \[ \] Bump outdated dependencies' "$QA"

# A stand-in for the CLI's permission check: a Bash command runs only when an --allowedTools rule matches it
# exactly, or as "Bash(prefix *)" with any arguments; otherwise the call ends with a permission denial.
export STUB_REAL=$SRC/tests/stub-claude.sh
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
[ "$(head -n1 "$STUB_DIR/plan")" = deps ] || exec "$STUB_REAL" "$@"
echo "$*" >> "$STUB_DIR/calls.log"; sed -i 1d "$STUB_DIR/plan"
id=$(sed -n 's/^## Item \([0-9a-f]*\).*/\1/p' | head -n1)
args=("$@")
allowed() {
  local a p
  for a in "${args[@]}"; do
    case $a in 'Bash('*')') p=${a#Bash(}; p=${p%)} ;; *) continue ;; esac
    [ "$p" = "$1" ] && return 0
    case $p in *'*') p=${p%\*}; p=${p% }; [[ $1 == "$p" || $1 == "$p "* ]] && return 0 ;; esac
  done
  return 1
}
deny() {
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.3,"permission_denials":[{"tool_name":"Bash","tool_input":{"command":"%s"}}],"session_id":"d1","result":"denied"}\n' "$1"
  exit 0
}
allowed "npm outdated" || deny "npm outdated"
allowed "npm update" || allowed "npm update left-pad" || allowed "npm install left-pad@1.3.0" || deny "npm update"
echo '{"name":"app","version":"1.0.0","dependencies":{"left-pad":"^1.3.0"},"scripts":{"test":"bash scripts/verify.sh"}}' > package.json
echo '{"name":"app","lockfileVersion":3,"packages":{"node_modules/left-pad":{"version":"1.3.0"}}}' > package-lock.json
mkdir -p ".loop/artifacts/$id"; echo "npm outdated: none" > ".loop/artifacts/$id/outdated.txt"
git add -A && git commit -qm "$id bump" > /dev/null 2>&1
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"; export CLAUDE_BIN=$T/stub/claude.sh
plan deps review_pass
"$T/runner/run.sh" app >> "$LOG" 2>&1
check "the weekly dependency bump does not stop the run PERMISSION_DENIED" bash -c "! grep -q 'STOP_REASON=PERMISSION_DENIED' '$LOG'"
check "the weekly dependency bump leaves the app unpaused" [ ! -f "$T/data/paused/app" ]
check "the weekly dependency bump is done"                  grep -q '^- \[x\] Bump outdated dependencies' "$QA"
