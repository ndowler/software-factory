setup rungs
. "$T/runner/lib.sh"
check "sonnet escalates to opus/medium"          [ "$(next_rung sonnet:low)" = opus:medium ]
check "opus/medium escalates to opus/high"       [ "$(next_rung opus:medium)" = opus:high ]
check "ladder ends after opus/xhigh"             [ -z "$(next_rung opus:xhigh)" ]
