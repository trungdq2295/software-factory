#!/usr/bin/env bash
# Agent contract: gemini.sh PROMPT_FILE RESULT_FILE. See docs/usage.md.
# MODEL may be a comma-separated list: each model is tried in turn while the earlier
# ones fail without touching the working tree (for example when Google is overloaded).
set -uo pipefail
prompt=$1 result=$2
raw="${result%.json}.raw.jsonl"
: > "$raw"

IFS=',' read -r -a models <<< "${MODEL:-gemini-3.8-flash,gemini-3.5-flash-lite}"

run_model() {
  # --skip-trust: headless runs in a fresh checkout refuse to start without it.
  # stream-json prints one event per line as it happens. Keep all of them, and show
  # tool calls and the final result in the job log so a run can be followed live.
  npx -y @google/gemini-cli@0.74.1 -p "$(cat "$prompt")" --model "$1" \
    --approval-mode yolo --skip-trust --output-format stream-json < /dev/null |
    tee -a "$raw" |
    jq -R --unbuffered -r '
      fromjson? |
      if .type == "init" then "gemini: started, model \(.model // "default")"
      elif .type == "tool_use" then "gemini: \(.tool_name) \(.parameters | tostring | .[0:150])"
      elif .type == "result" then "gemini: finished, \(.status) \(.error.message // "")"
      else empty end' >&2
  return "${PIPESTATUS[0]}"
}

status=1
for model in "${models[@]}"; do
  echo "gemini: trying model $model" >&2
  start=$(wc -l < "$raw")
  run_model "$model"
  status=$?
  last=$(tail -n +"$((start + 1))" "$raw" | jq -R -s -r 'split("\n") | map(fromjson? // empty | select(.type == "result")) | last | .status // "none"')
  [ "$status" = 0 ] && [ "$last" = success ] && break
  if [ -n "$(git status --porcelain)" ]; then
    echo "gemini: $model failed after changing files, not falling back" >&2
    break
  fi
  echo "gemini: $model failed (exit $status, result $last)" >&2
done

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
