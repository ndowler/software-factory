# README "Day to day": "Supervised start: MAX_ITERS=1 factory run <app>, read every diff, ten times" and "Review: ...
# delete the local branch when PUSH=0 ... The dispatcher starts the next run only after that." A second manual run made
# while the first run's branch still waits for review must not make the factory forget that first branch: its items are
# ticked done, so once nothing names the branch its work is never merged and never redone.
setup pending-overwritten
item "Fix bug A" bug
item "Fix bug B" bug
item "Fix bug C" bug
plan ok review_pass
MAX_ITEMS=1 "$T/runner/run.sh" t > "$LOG" 2>&1
b1=$(cat "$T/data/pending/t" 2>/dev/null)
has_work() { [ -n "$1" ] && [ "$(git -C "$R" rev-list --count "main..$1" 2>/dev/null)" -gt 0 ]; }
check "first run leaves its branch for review" has_work "$b1"
sleep 1
# The operator starts another supervised run before reviewing the first one.
plan ok review_pass
MAX_ITEMS=1 "$T/runner/run.sh" t >> "$LOG" 2>&1
# The operator reviews and deletes the branch the factory now names (any factory branch except the first one).
for b in $(git -C "$R" for-each-ref --format='%(refname:short)' refs/heads/factory/); do
  [ "$b" = "$b1" ] || git -C "$R" branch -q -D "$b"
done
: > "$T/stub/calls.log"
plan ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "the first run's branch with item A's work still exists" has_work "$b1"
check "dispatch still waits for review of the first run's branch instead of starting a run" \
  bash -c "grep -q 'waiting for review of $b1' '$LOG' && [ ! -s '$T/stub/calls.log' ]"
check "factory status still names the first run's branch" bash -c "'$T/bin/factory' status | grep -q '$b1'"
