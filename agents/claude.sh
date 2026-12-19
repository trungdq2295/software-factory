#!/usr/bin/env bash
# Agent contract: claude.sh PROMPT_FILE RESULT_FILE. See docs/usage.md.
set -uo pipefail
prompt=$1 result=$2
raw="${result%.json}.raw.json"

args=(-p "$(cat "$prompt")" --model "${MODEL:-claude-sonnet-5-5}" --permission-mode bypassPermissions --output-format json)
[ -n "${MAX_BUDGET_USD:-}" ] && args+=(--max-budget-usd "$MAX_BUDGET_USD")

status=0
npx -y @anthropic-ai/claude-code@2.1.351 "${args[@]}" > "$raw" || status=$?

jq --argjson status "$status" \
  '{ok: ($status == 0 and .is_error == false), summary: .result, turns: .num_turns, cost_usd: .total_cost_usd}' \
  "$raw" > "$result" 2>/dev/null ||
  jq -n --arg s "agent exited $status without a JSON result" '{ok: false, summary: $s, turns: null, cost_usd: null}' > "$result"
