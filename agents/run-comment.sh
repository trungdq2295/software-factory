#!/usr/bin/env bash
# run-comment.sh BODY_FILE: replaces the body of this run's issue comment (COMMENT_ID),
# or posts a new comment when there is none yet. Prints the comment id.
# Needs GH_TOKEN, GH_REPO, ISSUE; COMMENT_ID optional.
set -euo pipefail
if [ -n "${COMMENT_ID:-}" ]; then
  gh api -X PATCH "repos/$GH_REPO/issues/comments/$COMMENT_ID" -F body=@"$1" --jq .id
else
  gh api "repos/$GH_REPO/issues/$ISSUE/comments" -F body=@"$1" --jq .id
fi
