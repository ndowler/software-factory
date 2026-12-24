setup capped
item "Fix bug" bug
plan capped ok review_pass
run
check "capped attempt escalates, not pauses"     stop_is SUCCESS
