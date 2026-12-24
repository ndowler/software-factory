# README "Day to day": "Review: ... merge the PR (or delete the local branch when PUSH=0). The dispatcher starts
# the next run only after that." With PUSH=1 and a push that fails (expired token, network), there is no PR to
# merge or close. Once the operator deletes the unpushed branch, dispatch must not keep waiting for a PR forever.
setup push-failed-stuck
git clone -q --bare "$R" "$T/origin.git"
git -C "$R" remote add origin "$T/origin.git"
printf '#!/bin/sh\necho "push rejected" >&2\nexit 1\n' > "$T/origin.git/hooks/pre-receive"
chmod +x "$T/origin.git/hooks/pre-receive"
mkdir -p "$T/ghbin"
printf '#!/usr/bin/env bash\necho "no pull requests found" >&2\nexit 1\n' > "$T/ghbin/gh"
chmod +x "$T/ghbin/gh"
export PATH="$T/ghbin:$PATH"
printf 'GH_REPO=o/r\nPUSH=1\n' >> "$T/repos/t.env"

item "First" feature
plan ok review_pass
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "first run finishes and its push fails" bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && grep -q 'push or PR failed' '$T/data/notifications.log'"
br=$(cat "$T/data/pending/t" 2>/dev/null)
[ -n "$br" ] && git -C "$R" branch -q -D "$br"

item "Second" feature
plan ok review_pass
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "after the unpushed branch is deleted, dispatch runs the next item" grep -q 'STOP_REASON=' "$LOG"
