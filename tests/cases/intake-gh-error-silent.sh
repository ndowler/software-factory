# README: "Add work: ... label an issue `agent-ready`"; dispatch.sh is the "Cron entry: intake (inbox, `agent-ready`
# issues, Dependabot)". Under cron the gh login is often missing (keyring not reachable), and the one-repo token the
# README asks for may lack the Dependabot-alerts permission. Then every dispatch reads no issues and no alerts and
# says nothing: the operator's labelled issues are ignored forever with no line in dispatch.log or notifications.log.
setup intake-gh-error-silent
mkdir -p "$T/ghbin"
printf '#!/usr/bin/env bash\necho "HTTP 401: Bad credentials (https://api.github.com/graphql)" >&2\nexit 1\n' > "$T/ghbin/gh"
chmod +x "$T/ghbin/gh"
export PATH="$T/ghbin:$PATH"
printf 'GH_REPO=o/r\n' >> "$T/repos/t.env"
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "dispatch tells the operator that GitHub intake failed" \
  bash -c "cat '$LOG' '$T/data/notifications.log' 2>/dev/null | grep -Eiqw 'gh|github|agent-ready|dependabot|401|credentials'"
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "it is logged again, but notified once a day" bash -c "grep -q 'cannot read' '$LOG' && [ \$(grep -c 'cannot read agent-ready' '$T/data/notifications.log') = 1 ]"
