#!/usr/bin/env bash
# progress.sh LOG_FILE: while the agent runs, keep one issue comment updated with the
# last lines of LOG_FILE. Stops after LOG_FILE.done appears. Needs GH_TOKEN, GH_REPO,
# ISSUE, AGENT and RUN_URL. With COMMENT_ID set, edits that comment instead of posting one.
set -uo pipefail
log=$1
interval=${PROGRESS_INTERVAL:-60}
comment_id=${COMMENT_ID:-}

post() {
  local state=$1 body
  body=$(
    printf '**Factory agent %s** (agent: %s) · [run](%s)\n\nUpdated %s UTC\n\n```text\n' \
      "$state" "$AGENT" "$RUN_URL" "$(date -u +%H:%M:%S)"
    grep -vE '^[[:space:]]+at ' "$log" | tail -n 20 | cut -c1-200
    printf '```\n'
  )
  if [ -z "$comment_id" ]; then
    comment_id=$(gh api "repos/$GH_REPO/issues/$ISSUE/comments" -f body="$body" --jq .id) || comment_id=""
  else
    gh api -X PATCH "repos/$GH_REPO/issues/comments/$comment_id" -f body="$body" > /dev/null || true
  fi
}

post "running"
while [ ! -e "$log.done" ]; do
  for _ in $(seq "$interval"); do
    [ -e "$log.done" ] && break
    sleep 1
  done
  [ -e "$log.done" ] || post "running"
done
post "finished"
