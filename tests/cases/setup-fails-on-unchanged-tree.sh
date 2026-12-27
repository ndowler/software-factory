# A SETUP failure on a tree SETUP already passed on (the agent committed nothing) is infrastructure, e.g. an npm ci
# network blip. It must stop SETUP_ERROR and leave the item open, not burn the ladder and mark the item failed.
setup setup-fails-on-unchanged-tree
# Stands in for a network outage: passes on its first call (run start), fails on every later one.
echo "SETUP='n=\$(cat \"$T/setup.count\" 2>/dev/null || echo 0); echo \$((n+1)) > \"$T/setup.count\"; [ \"\$n\" -eq 0 ]'" >> "$T/repos/t.env"
item "Add a thing" feature
plan nocommit nocommit
run
check "the run stops SETUP_ERROR" grep -q 'STOP_REASON=SETUP_ERROR' "$LOG"
check "the item is still open" grep -q '^- \[ \] Add a thing' "$Q"
check "the item is not marked failed" bash -c "! grep -q '^- \[!\]' '$Q'"
check "at most one agent call was made" [ "$(wc -l < "$T/stub/calls.log")" -le 1 ]
