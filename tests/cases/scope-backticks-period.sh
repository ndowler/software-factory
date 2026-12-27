setup scope-backticks-period
item "Fix bug" bug '`src/`.'
plan scope
run
check "a change outside a backticked Scope path ending in a period stops GUARD_SCOPE" stop_is GUARD_SCOPE
