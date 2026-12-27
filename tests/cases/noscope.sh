setup noscope
item "Fix bug" bug ""
run
check "no Scope line: BLOCKED, no agent call"    bash -c "grep -q 'STOP_REASON=BLOCKED ' '$LOG' && [ ! -s '$T/stub/calls.log' ]"
