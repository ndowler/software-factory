setup blocked
item "Restyle badge" feature
plan blocked
run
check "blocker stops BLOCKED, question saved"    bash -c "grep -q 'STOP_REASON=BLOCKED ' '$LOG' && grep -q 'Which color' '$Q'"
