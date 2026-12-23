setup deny
item "Fix bug" bug
plan deny
run
check "denial stops PERMISSION_DENIED"           stop_is PERMISSION_DENIED
check "repo paused, item left open"              bash -c "[ -f '$T/data/paused/t' ] && grep -q '^- \[ \] Fix bug' '$Q'"
