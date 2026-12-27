setup edittest
item "Fix bug" bug "src/, tests/"
plan edittest
run
check "editing a test stops GUARD_PROTECTED"     stop_is GUARD_PROTECTED
