#!/usr/bin/env bash
# Agent contract: claude.sh PROMPT_FILE RESULT_FILE. See docs/usage.md.
set -uo pipefail
prompt=$1 result=$2
raw="${result%.json}.raw.jsonl"

args=(-p "$(cat "$prompt")" --model "${MODEL:-claude-sonnet-5-5}" --permission-mode bypassPermissions --output-format stream-json --verbose)
[ -n "${MAX_BUDGET_USD:-}" ] && args+=(--max-budget-usd "$MAX_BUDGET_USD")

# stream-json prints one event per line as it happens. Keep all of them, and show
# the model, each tool call and the final result in the job log.
npx -y @anthropic-ai/claude-code@2.1.351 "${args[@]}" < /dev/null |
  tee "$raw" |
  jq -R --unbuffered -r '
    fromjson? |
    if .type == "system" and .subtype == "init" then "claude: started, model \(.model)"
    elif .type == "assistant" then
      .message.content[]? | select(.type == "tool_use") | "claude: \(.name) \(.input | tostring | .[0:150])"
    elif .type == "result" then "claude: finished, \(.subtype), \(.num_turns) turns"
    else empty end' >&2
status=${PIPESTATUS[0]}

jq -R -s --argjson status "$status" '
  split("\n") | map(fromjson? // empty | select(.type == "result")) | last as $r |
  if $r == null then
    {ok: false, summary: "agent exited \($status) without a JSON result", turns: null, cost_usd: null}
  else
    {ok: ($status == 0 and $r.is_error == false), summary: $r.result, turns: $r.num_turns, cost_usd: $r.total_cost_usd}
  end' "$raw" > "$result"
