setup nightly
(cd "$R" && touch src/BROKEN && git add -A && git commit -qm "break main")
plan triage_item
"$T/runner/nightly.sh" t > "$LOG" 2>&1
check "red default branch becomes a red item"    bash -c "grep -q '^  - type: red' '$Q' && grep -q '^  - from: red:' '$Q'"
(cd "$R" && echo x > src/x && git add -A && git commit -qm "still red")
"$T/runner/nightly.sh" t > "$LOG" 2>&1
check "no second red item while one is open"     bash -c "[ \$(grep -c '^- \[ \]' '$Q') = 1 ] && [ ! -s '$T/stub/plan' ]"
check "nightly leaves no worktree behind"        bash -c "cd '$R' && [ \$(git worktree list | wc -l) = 1 ]"
