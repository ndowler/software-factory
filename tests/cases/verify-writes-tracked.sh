# `factory init` makes VERIFY from the repo's npm scripts ("npm run lint && npm run test"), and many lint scripts
# fix what they can in place (eslint --fix, prettier --write, biome --write). Such a verifier rewrites a file the
# agent committed and still exits 0. The run passes the item, but the factory worktree is left with that tracked
# edit: the run cannot detach from its branch, and the next run stops DIRTY_TREE and pauses the app after every
# such run. The worktree is the factory's own (README: "Runs never touch your checkout"); what its own verifier
# wrote there must not block the next run, as SETUP output already must not.
setup verify-writes-tracked
echo "VERIFY='scripts/verify.sh && for f in src/f*.txt; do echo formatted > \"\$f\"; done'" >> "$T/repos/t.env"
item "Add A" feature
plan ok review_pass
run
check "the first run passes its item" grep -q '^- \[x\] Add A' "$Q"
item "Add B" feature
plan ok review_pass
"$T/runner/run.sh" t >> "$LOG" 2>&1
check "the next run is not stopped by the verifier's edit" bash -c "! grep -q 'STOP_REASON=DIRTY_TREE' '$LOG' && [ ! -f '$T/data/paused/t' ]"
check "the next run passes its item" grep -q '^- \[x\] Add B' "$Q"
