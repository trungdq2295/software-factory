#!/usr/bin/env bash
# clarify.sh AGENT DECISION_FILE: asks the agent whether the issue is clear enough to build
# without guessing. The agent writes no code here; it only writes DECISION_FILE:
#   {"ready": true,  "questions": []}
#   {"ready": false, "questions": ["...", ...]}
# Exits 0 with a valid decision, 1 otherwise. Needs TITLE, BODY, DISCUSSION_FILE, ISSUE.
set -uo pipefail
agent=$1 decision=$2
here=$(cd "$(dirname "$0")" && pwd)
prompt="$(dirname "$decision")/clarify-prompt.md"
: > "$decision"

cat > "$prompt" <<EOF
You are reviewing GitHub issue #$ISSUE before anyone implements it. Do not change any file in this repository.

Title: $TITLE

$BODY

## Discussion so far

$(cat "$DISCUSSION_FILE")

## Your task

Read README.md, docs/ and the code you need. Decide whether the issue and the discussion are clear enough to implement without guessing about anything that matters: scope, structure, naming, behaviour. Small choices a reviewer would accept either way are not worth a question.

If something under "Acceptance criteria" or in the description cannot be checked by code (for example "scalable" or "clean"), ask how to make it checkable and propose concrete rules.

Write your decision as JSON to $decision and put nothing else in that file:

{"ready": true, "questions": []}

or

{"ready": false, "questions": ["...", "..."]}

Ask at most 5 questions. In each question, name the options you see and the one you would pick.
EOF

"$here/$agent.sh" "$prompt" "${decision%.json}.agent.json"

jq -e '
  (.ready | type == "boolean") and
  (.questions | type == "array") and
  (all(.questions[]; type == "string" and length > 0)) and
  (.questions | length <= 5) and
  (if .ready then (.questions | length == 0) else (.questions | length > 0) end)
' "$decision" > /dev/null 2>&1 || {
  echo "clarify: invalid decision in $decision:" >&2
  head -c 2000 "$decision" >&2
  exit 1
}
jq -c . "$decision"
