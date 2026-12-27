setup uncommitted
item "Fix bug" bug
plan uncommitted nocommit
run
check "uncommitted work dropped, counts as stall" bash -c "grep -q 'STOP_REASON=NO_PROGRESS ' '$LOG' && [ -f '$(item_dir)/uncommitted-1.patch' ]"
