setup addtest
item "Fix bug" bug "src/, tests/"
plan addtest review_pass
run
check "adding a new test is allowed"             stop_is SUCCESS
