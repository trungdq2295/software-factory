#!/usr/bin/env bash
# Agent contract: gemini.sh PROMPT_FILE RESULT_FILE. See docs/usage.md.
set -uo pipefail
prompt=$1 result=$2
raw="${result%.json}.raw.jsonl"

# --skip-trust: headless runs in a fresh checkout refuse to start without it.
args=(-p "$(cat "$prompt")" --approval-mode yolo --skip-trust --output-format stream-json)
[ -n "${MODEL:-}" ] && args+=(--model "$MODEL")

# stream-json prints one event per line as it happens. Keep all of them, and show
# tool calls and the final result in the job log so a run can be followed live.
npx -y @google/gemini-cli@0.74.1 "${args[@]}" < /dev/null |
  tee "$raw" |
  jq -R --unbuffered -r '
    fromjson? |
    if .type == "init" then "gemini: started, model \(.model // "default")"
    elif .type == "tool_use" then "gemini: \(.tool_name) \(.parameters | tostring | .[0:150])"
    elif .type == "result" then "gemini: finished, \(.status) \(.error.message // "")"
    else empty end' >&2
status=${PIPESTATUS[0]}

jq -R -s --argjson status "$status" '
  split("\n") | map(fromjson? // empty) as $events |
  ($events | map(select(.type == "result")) | last) as $r |
  if $r == null then
    {ok: false, summary: "agent exited \($status) without a JSON result", turns: null, cost_usd: null}
  else
    {ok: ($status == 0 and $r.status == "success"),
     summary: ($events | map(select(.type == "message" and .role == "assistant") | .content) | join("")),
     turns: null, cost_usd: null}
  end' "$raw" > "$result"
