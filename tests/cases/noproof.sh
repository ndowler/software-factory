setup noproof
item "Fix bug" bug
plan noproof ok review_pass
run
check "missing proof fails the attempt"          bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && grep -q 'No proof' '$(item_dir)/failure.txt'"
