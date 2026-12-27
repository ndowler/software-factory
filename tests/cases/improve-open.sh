export IMPROVE_DRY=1  # one clean round is enough here; improve-bar covers the default of two
improve_setup improve fails
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: an unfixed defect is never BAR_MET"    grep -q 'STOP_REASON=OPEN_FINDINGS .* fixed=0 open=1 ' "$LOG"
check "improve: no branch when nothing was fixed"      [ -z "$(git -C "$T/f" branch --list 'improve/*')" ]
