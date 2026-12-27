# DECISIONS.md: apps run in parallel and "The daily cap still sums spend across all apps." App b starts while
# app a's run is still going (verifying its first item). Every dollar either app spends counts toward the one
# $1 daily cap, so the two runs together must not spend more than $1 today.
setup cap-parallel-midrun
export DAILY_USD_CAP=1
item "Fix bug in b" bug
# App a: its own copy of the repo; its verifier waits for $T/go so the run is mid-item when b starts.
cp -r "$R" "$T/repo2"
cat > "$T/wait.sh" <<EOF
touch "$T/a-verifying"
for i in \$(seq 300); do [ -f "$T/go" ] && exit 0; sleep 0.1; done
exit 0
EOF
sed -e "s#^REPO_DIR=.*#REPO_DIR=$T/repo2#" -e "s#^VERIFY=.*#VERIFY='bash $T/wait.sh'#" "$T/repos/t.env" > "$T/repos/a.env"
Q=$T/data/queue/a.md item "Fix bug in a" bug
# Stub: impl commits work plus proof and costs $0.40; review passes. Neither spends more than the budget it is given.
cat > "$T/stub/spend.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
b=0; prev=""; review=0
for a in "$@"; do [ "$prev" = --max-budget-usd ] && b=$a; [ "$a" = dontAsk ] && review=1; prev=$a; done
c=$(awk -v b="$b" 'BEGIN { printf "%.4f", (b < 0.4) ? b : 0.4 }')
if [ "$review" = 1 ]; then
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":%s,"permission_denials":[],"structured_output":{"verdict":"pass","summary":"fine","findings":[]}}\n' "$c"
  exit 0
fi
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
echo "$id" > "src/$id.txt"; mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
git add -A > /dev/null 2>&1; git commit -qm "$id" > /dev/null 2>&1
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":%s,"permission_denials":[],"session_id":"s","result":"done"}\n' "$c"
EOF
chmod +x "$T/stub/spend.sh"
export CLAUDE_BIN=$T/stub/spend.sh
"$T/runner/run.sh" a > "$T/a.log" 2>&1 &
apid=$!
for i in $(seq 300); do [ -f "$T/a-verifying" ] && break; sleep 0.1; done
run
touch "$T/go"
wait "$apid"
cat "$T/a.log" >> "$LOG"
total=$(jq -s '[.[] | select(.kind != "run") | .cost_usd] | add // 0' "$T/data/runs.jsonl")
check "app a reached its verifier while app b ran" test -f "$T/a-verifying"
check "two apps together stay within the \$1 daily cap (spent \$$total today)" awk -v s="${total:-99}" 'BEGIN { exit !(s <= 1.0001) }'
