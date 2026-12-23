MAX_USD_RUN=0.6 setup budget
item "One" bug
item "Two" bug
plan ok review_pass ok review_pass
run
check "dollar cap stops BUDGET_USD after 1 item" bash -c "grep -q 'STOP_REASON=BUDGET_USD .*items_done=1 ' '$LOG'"
