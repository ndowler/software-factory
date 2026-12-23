improve_setup improve fixes
"$T/f/runner/improve.sh" > "$LOG" 2>&1
B=$(git -C "$T/f" branch --list 'improve/*' | tr -d ' ')
check "improve: fixes the defect, then stops BAR_MET"  grep -q 'STOP_REASON=BAR_MET .* rounds=3 fixed=1 open=0 ' "$LOG"
check "improve: branch holds the fix and its test"     bash -c "cd '$T/f' && git cat-file -e '$B:tests/cases/bug.sh' && ! git cat-file -e '$B:runner/BUG' 2>/dev/null"
check "improve: a test that passes is thrown out"      bash -c "! git -C '$T/f' cat-file -e '$B:tests/cases/bogus.sh' 2>/dev/null && grep -q 'its test does not fail' '$T'/data/improve/*/findings.jsonl"
check "improve: your checkout is untouched"            bash -c "cd '$T/f' && [ -f runner/BUG ] && [ \$(git branch --show-current) = main ] && [ -z \"\$(git status --porcelain)\" ]"
# 6 finders, 1 admission, 1 fix, 1 review at $0.10 each.
check "improve: all spend is counted"                  [ "$(jq -s 'map(select(.kind == "improve"))[0].cost_usd * 100 | round' "$T/data/runs.jsonl")" = 90 ]
