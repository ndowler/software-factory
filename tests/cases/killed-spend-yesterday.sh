setup killed-spend-yesterday
# A run killed yesterday and recovered today is stamped with when it spent, so it stays out of today's cap.
mkdir -p "$T/data/inflight"
y=$(date -d yesterday +%Y%m%d)
yd=$(date -d yesterday +%Y-%m-%d)
echo 5 > "$T/data/inflight/$y-235900-t"
touch -d "$yd 23:59:00" "$T/data/inflight/$y-235900-t"
. "$T/runner/lib.sh"
load_repo t
recover_killed > "$LOG" 2>&1
ts=$(jq -r --arg r "$y-235900-t" 'select(.run == $r and .outcome == "killed" and .cost_usd == 5) | .ts' "$T/data/runs.jsonl")
check "killed row is stamped with yesterday" [ "${ts%%T*}" = "$yd" ]
check "inflight file is gone" [ ! -e "$T/data/inflight/$y-235900-t" ]
check "spent_today excludes it" awk -v s="$(spent_today)" 'BEGIN { exit !(s == 0) }'
