# README "How a run decides": "Fail: feed the failure into the next attempt one rung up", and DECISIONS.md: "Hitting
# the per-item budget, turn or clock cap escalates; other agent errors pause the repo ... an error is infrastructure".
# run.sh reruns SETUP (npm ci) before the verifier of every attempt. When the agent's own commit breaks it (a
# dependency bump that leaves package.json and package-lock.json out of sync: npm ci refuses to install), that is a
# failed attempt, not broken infrastructure. The item must escalate and pass on the fixed attempt; the run must not
# stop SETUP_ERROR and pause the app until a person runs `factory resume`.
setup setup-broken-by-agent
# Stands in for npm ci: fails while the committed tree is out of sync (src/BROKEN), like a lockfile mismatch.
echo "SETUP='[ ! -f src/BROKEN ] || { echo \"npm ci: package.json and package-lock.json are not in sync\"; exit 1; }'" >> "$T/repos/t.env"
item "Bump outdated dependencies" maintenance
# Attempt 1 commits the out-of-sync change; attempt 2 (one rung up) repairs it; then the review passes.
plan break fix review_pass
run
check "the agent's broken commit does not pause the app" [ ! -f "$T/data/paused/t" ]
check "the run does not stop SETUP_ERROR on a failed attempt" bash -c "! grep -q 'STOP_REASON=SETUP_ERROR' '$LOG'"
check "the item escalates and is done on the repaired attempt" grep -q '^- \[x\] Bump outdated dependencies' "$Q"
