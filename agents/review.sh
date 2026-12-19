#!/usr/bin/env bash
# review.sh AGENT FINDINGS_FILE: a fresh agent session reviews the factory's change.
# The agent changes no file; it only writes FINDINGS_FILE:
#   {"findings": [{"file": "path", "line": 12, "severity": "bug|risk|question", "text": "..."}]}
# Prints the review body as markdown. Exits 1 on invalid findings.
# Needs TITLE, BODY, ISSUE, DIFF_FILE, CRITERIA_FILE.
set -uo pipefail
agent=$1 findings=$2
here=$(cd "$(dirname "$0")" && pwd)
prompt="$(dirname "$findings")/review-prompt.md"
: > "$findings"

cat > "$prompt" <<EOF
You are reviewing a pull request that another agent wrote for GitHub issue #$ISSUE. Do not change any file.

Title: $TITLE

$BODY

## Acceptance criteria results

$(cat "$CRITERIA_FILE")

## The change

The diff is in $DIFF_FILE and the repository is checked out with the change applied. Read README.md, docs/ and any code you need.

## Your task

Find what a careful senior reviewer would block or ask about:
- bugs and broken edge cases,
- anything the issue asks for that the change does not do, or does differently,
- changes the issue did not ask for,
- conflicts with docs/ (architecture, conventions).

Skip style and naming preferences unless they contradict the issue or docs. Passing acceptance criteria are not proof; check what they do not cover.

Write your findings as JSON to $findings and put nothing else in that file. At most 10, most important first. An empty list is a valid answer:

{"findings": [{"file": "backend/x.go", "line": 12, "severity": "bug", "text": "..."}]}

severity is one of bug, risk, question. line may be null.
EOF

"$here/$agent.sh" "$prompt" "${findings%.json}.agent.json"

jq -e '
  (.findings | type == "array") and (.findings | length <= 10) and
  all(.findings[];
    (.file | type == "string") and
    (.line == null or (.line | type == "number")) and
    (.severity | IN("bug", "risk", "question")) and
    (.text | type == "string" and length > 0))
' "$findings" > /dev/null 2>&1 || {
  echo "review: invalid findings in $findings:" >&2
  head -c 2000 "$findings" >&2
  exit 1
}

jq -r '
  if (.findings | length) == 0 then "Factory review: no findings."
  else
    "Factory review (a separate agent session; it comments, it never approves):\n",
    (.findings[] | "- **\(.severity)** `\(.file)\(if .line then ":\(.line)" else "" end)`: \(.text)")
  end' "$findings"
