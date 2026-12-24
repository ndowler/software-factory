setup scope
item "Fix bug" bug "src/"
plan scope
run
check "change outside Scope stops GUARD_SCOPE"   stop_is GUARD_SCOPE
