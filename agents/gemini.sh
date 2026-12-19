#!/usr/bin/env bash
# Agent contract: gemini.sh PROMPT_FILE RESULT_FILE. See docs/usage.md.
set -uo pipefail
prompt=$1 result=$2
raw="${result%.json}.raw.json"

# --skip-trust: headless runs in a fresh checkout refuse to start without it.
args=(-p "$(cat "$prompt")" --approval-mode yolo --skip-trust --output-format json)
[ -n "${MODEL:-}" ] && args+=(--model "$MODEL")

status=0
npx -y @google/gemini-cli@0.74.1 "${args[@]}" > "$raw" || status=$?

jq -e --argjson status "$status" \
  '{ok: ($status == 0 and .response != null), summary: .response, turns: null, cost_usd: null}' \
  "$raw" > "$result" 2>/dev/null ||
  jq -n --arg s "agent exited $status without a JSON result" '{ok: false, summary: $s, turns: null, cost_usd: null}' > "$result"
