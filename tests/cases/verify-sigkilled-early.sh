# A verifier killed by SIGKILL long before VERIFY_TIMEOUT (OOM killer) exits 137 via timeout; that is a failed verify, not VERIFY_TIMEOUT.
setup verify-sigkilled-early
cat > "$T/stub/vkill.sh" <<'EOF'
[ -e src/BROKEN ] && kill -9 $$
exec scripts/verify.sh
EOF
echo "VERIFY='bash \"$T/stub/vkill.sh\"'" >> "$T/repos/t.env"
echo "VERIFY_TIMEOUT=60s" >> "$T/repos/t.env"
item "Fix bug" bug
plan break fix review_pass
run
check "an early SIGKILLed verifier does not stop VERIFY_TIMEOUT" bash -c "! grep -q 'STOP_REASON=VERIFY_TIMEOUT' '$LOG'"
check "the repo is not paused"                [ ! -f "$T/data/paused/t" ]
check "the run ends SUCCESS after the retry"  stop_is SUCCESS
check "the failed verify escalates to opus"   bash -c "sed -n 2p '$T/stub/calls.log' | grep -q -- '--model claude-opus-5-5 --effort medium'"
