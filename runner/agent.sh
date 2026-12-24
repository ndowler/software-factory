#!/usr/bin/env bash
# The only file that knows the Claude Code CLI and its flags.
#   agent.sh <impl|read> <model> <effort> <budget-usd> <prompt-file>
# Prints the CLI's JSON result on stdout. Exit code is the CLI's; 124 means the wall-clock timeout hit; 137 after that long means it also needed SIGKILL.
# Env: ALLOW_TOOLS   impl only: ';'-separated permission rules, e.g. "Read;Edit;Bash(npm test)"
#      SCHEMA_FILE   JSON Schema for structured output (lands in .structured_output)
#      SYSTEM_FILE   appended to the system prompt (CLAUDE.md, so --bare runs keep the repo rules)
#      AGENT_TIMEOUT wall clock, default 45m      AGENT_BARE=1 adds --bare (needs FACTORY_AUTH=api)
#      FACTORY_AUTH  oauth (default): Claude subscription login; api: bills ANTHROPIC_API_KEY
#      FACTORY_AUTH_ENV  file sourced for auth vars    ALLOW_FABLE=1  set only for an item's own model: tag
#      CLAUDE_BIN    default claude; tests point it at a stub
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
[ $# -eq 5 ] || { echo "usage: agent.sh <impl|read> <model> <effort> <budget-usd> <prompt-file>" >&2; exit 2; }
role=$1 effort=$3 budget=$4 prompt=$5
model=$(jq -r --arg m "$2" '.models[$m] // $m' "$here/../routing.json")

case $model in
  claude-fable-*) [ "${ALLOW_FABLE:-0}" = 1 ] || { echo "agent.sh: $model bills usage credits without a prompt; only an item's own model: tag may select it" >&2; exit 2; } ;;
esac
if [ -n "${FACTORY_AUTH_ENV:-}" ]; then set -a; . "$FACTORY_AUTH_ENV"; set +a; fi
case ${FACTORY_AUTH:-oauth} in
  oauth) # An API key in the env would override the subscription login, so drop it.
         unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN
         [ "${AGENT_BARE:-0}" = 1 ] && { echo "agent.sh: AGENT_BARE=1 skips the OAuth login; set FACTORY_AUTH=api" >&2; exit 2; } ;;
  api)   [ -n "${ANTHROPIC_API_KEY:-}" ] || { echo "agent.sh: FACTORY_AUTH=api needs ANTHROPIC_API_KEY" >&2; exit 2; } ;;
  *)     echo "agent.sh: FACTORY_AUTH must be oauth or api" >&2; exit 2 ;;
esac

args=(-p --model "$model" --effort "$effort" --max-budget-usd "$budget"
      --output-format json --permission-prompts none
      # Without these, your own plugins, hooks and MCP servers load into every call (measured: 217k tokens, $0.22).
      --setting-sources project --strict-mcp-config)
case $role in
  impl)
    IFS=';' read -ra rules <<<"${ALLOW_TOOLS:?ALLOW_TOOLS is required for impl}"
    args+=(--permission-mode acceptEdits --tools "Read,Edit,Write,Grep,Glob,Bash" --allowedTools "${rules[@]}") ;;
  read)
    args+=(--permission-mode dontAsk --tools "Read,Grep,Glob" --allowedTools Read Grep Glob) ;;
  *) echo "agent.sh: role must be impl or read" >&2; exit 2 ;;
esac
[ -n "${SCHEMA_FILE:-}" ] && args+=(--json-schema "$(cat "$SCHEMA_FILE")")
[ -n "${SYSTEM_FILE:-}" ] && [ -f "$SYSTEM_FILE" ] && args+=(--append-system-prompt-file "$SYSTEM_FILE")
[ "${AGENT_BARE:-0}" = 1 ] && args+=(--bare)

# The prompt goes in on stdin: diffs overflow the argument limit, and -p reads stdin as the prompt.
exec timeout --kill-after=30s "${AGENT_TIMEOUT:-45m}" "${CLAUDE_BIN:-claude}" "${args[@]}" < "$prompt"
