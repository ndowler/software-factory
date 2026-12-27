setup nightly-setup-fail
# The default branch is green, but tonight SETUP (npm ci) fails: the registry is down. nightly.sh promises that a
# *red branch* becomes the top item; a failed install is infrastructure (run.sh calls it SETUP_ERROR), not red code.
# It must not file a top-priority red item (Opus, $3 a try) for a branch that passes, and it must say setup failed.
{ echo "SETUP='[ -n \"\${DEPS_DOWN:-}\" ] && exit 1; touch .deps'"
  echo "VERIFY='test -f .deps'"; } >> "$T/repos/t.env"
"$T/runner/nightly.sh" t > "$LOG" 2>&1
check "green branch with working setup files nothing" [ "$(grep -c '^- \[ \]' "$Q")" = 0 ]
check "a working setup sends no setup alert" bash -c "! grep -qi setup '$T/data/notifications.log' 2>/dev/null"
plan triage_item
DEPS_DOWN=1 "$T/runner/nightly.sh" t > "$LOG" 2>&1
check "failed setup files no red item"            [ "$(grep -c '^- \[ \]' "$Q")" = 0 ]
check "nightly tells the operator setup failed"   grep -qi setup "$T/data/notifications.log"
