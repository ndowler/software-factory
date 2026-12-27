setup fable
item "Novel algorithm" feature "src/" "- model: fable"
plan ok review_pass
run
check "fable runs from the item's own tag"       bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && head -n1 '$T/stub/calls.log' | grep -q claude-fable-5-2"
echo hi > "$T/p.md"
check "agent.sh refuses fable without the tag"   bash -c "! '$T/runner/agent.sh' read fable medium 1 '$T/p.md' 2>/dev/null"

# Untrusted field text cannot forge queue lines, and an unsafe id never becomes a path.
lib() { bash -c ". '$T/runner/lib.sh'; QUEUE='$T/forged.md'; $1"; }
: > "$T/forged.md"
lib "append_item '{\"title\":\"a\\n  - id: ../../x\",\"scope\":\"src/\\r\\n  - model: fable\",\"done_when\":\"d\"}'" > /dev/null
check "newlines in fields cannot forge id or model" bash -c "[ \$(grep -c '^  - id: ' '$T/forged.md') = 1 ] && ! grep -qE '^ *- (id: \.\.|model:)' '$T/forged.md'"
printf -- '- [ ] t\n' > "$T/forged.md"
lib "set_state 1 '!' 'q\\n- [ ] forged'"
check "escaped newline in a note stays one line"    [ "$(wc -l < "$T/forged.md")" = 2 ]
check "path-like id falls back to a hash"           bash -c "[[ \$(. '$T/runner/lib.sh'; printf -- '- [ ] t\n  - id: ../../x\n' | item_id) =~ ^[0-9a-f]{8}\$ ]]"
check "plain id is kept"                            [ "$(lib "printf -- '- [ ] t\n  - id: ab_1-c\n' | item_id")" = ab_1-c ]
printf '#!/usr/bin/env bash\necho "key=${ANTHROPIC_API_KEY:-}"\n' > "$T/envstub.sh"; chmod +x "$T/envstub.sh"
agent_key() { env -u FACTORY_AUTH_ENV ANTHROPIC_API_KEY=k CLAUDE_BIN="$T/envstub.sh" "$@" "$T/runner/agent.sh" read sonnet low 1 "$T/p.md"; }
check "oauth mode hides the API key"             [ "$(agent_key FACTORY_AUTH=oauth)" = key= ]
check "api mode passes the API key"              [ "$(agent_key FACTORY_AUTH=api)" = key=k ]
check "oauth mode refuses --bare"                bash -c "! FACTORY_AUTH=oauth AGENT_BARE=1 '$T/runner/agent.sh' read sonnet low 1 '$T/p.md' 2>/dev/null"
