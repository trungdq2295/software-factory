#!/usr/bin/env bash
# discussion.sh: prints the repo owner's comments on the issue, oldest first, so answers
# to clarifying questions reach the agent. Bot comments (progress, reports) are left out.
# Needs GH_TOKEN, GH_REPO, ISSUE and OWNER.
set -euo pipefail
gh api "repos/$GH_REPO/issues/$ISSUE/comments" --paginate \
  --jq ".[] | select(.user.login == \"$OWNER\") | \"**\(.user.login)** (\(.created_at)):\n\(.body)\n\""
