setup verify-inner-timeout
# The repo's own verifier wraps a slow check in `timeout`: when the agent's change makes that check hang, the
# verifier exits 124 within a second, long before VERIFY_TIMEOUT (15m). That is a failed attempt, not a factory timeout.
(
  cd "$R"
  printf '#!/usr/bin/env bash\n[ ! -f src/BROKEN ] || timeout 1 sleep 10\n' > scripts/verify.sh
  git add -A && git commit -qm "verify with an inner timeout"
)
item "Fix bug" bug
plan break fix review_pass
run
check "a verifier exit 124 before the deadline does not stop the run VERIFY_TIMEOUT" \
  bash -c "! grep -q 'STOP_REASON=VERIFY_TIMEOUT ' '$LOG'"
check "the app is not paused" [ ! -f "$T/data/paused/t" ]
check "the next attempt fixes the item"  grep -q '^- \[x\] Fix bug' "$Q"
