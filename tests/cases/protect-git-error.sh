setup protect-git-error
# No PROTECT line: run.sh protects the words of VERIFY. This VERIFY steps into src/ and back with "cd ..",
# so one of those words is "..", a path git rejects as outside the repository.
sed -i '/^PROTECT=/d; /^VERIFY=/d' "$T/repos/t.env"
echo "VERIFY='cd src && cd .. && scripts/verify.sh'" >> "$T/repos/t.env"
# The item may touch scripts/, and its agent weakens the verifier itself and commits that.
item "Tidy the scripts" bug "scripts/"
plan verify review_pass
run
check "a committed edit to the verifier stops GUARD_PROTECTED" stop_is GUARD_PROTECTED
check "the item that edited the verifier is not ticked done"   bash -c "! grep -q '^- \[x\]' '$Q'"
