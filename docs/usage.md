# Using the factory on a repo

Phase 1 is a reusable GitHub Actions workflow, [factory.yml](../.github/workflows/factory.yml). A target repo calls it when an issue gets the **factory** label.

## How a run goes

1. **gate**: the issue author and the person who added the label must both be the repo owner, and the issue must have a valid **Acceptance criteria** section. Otherwise the run comments on the issue and stops. The agent is not called and nothing is spent.
2. **agent**: Claude Code edits a fresh checkout. This job has a read-only token and cannot push. Its only output is a patch, saved as the **agent** artifact together with the prompt and the agent's JSON result (turns, cost, summary).
3. **verify**: a fresh runner applies the patch, starts the app and runs the criteria with the [criteria tool](../cmd/criteria/main.go). A patch that touches `.github/` is rejected.
4. **publish**: pushes the branch `factory/issue-N-run-ID`, runs the repo's own CI workflow on it and opens a PR when CI passes. This is the only job with a write token, and it never runs code the agent wrote.
5. **report**: if any step after the gate fails, a comment on the issue links to the run and shows the criteria results.

The repo owner reviews and merges the PR. The bot opened it, so the owner's code-owner approval counts.

## Adding it to a repo

1. Add a caller workflow, see [mini-bank's](https://github.com/trungdq2295/mini-bank/blob/main/.github/workflows/factory.yml). Pin `uses:` to a software-factory commit SHA and pass the same SHA as **factory_ref**.
2. Add `workflow_dispatch:` to the repo's CI workflow, so the factory can run it on its branch. Pushes made with the workflow token do not start workflows by themselves.
3. Add one secret for Claude Code:
   - **CLAUDE_CODE_OAUTH_TOKEN** (uses your Claude subscription): run `claude setup-token`, then `gh secret set CLAUDE_CODE_OAUTH_TOKEN -R OWNER/REPO`. Runs count against the plan's usage limits.
   - **ANTHROPIC_API_KEY** (pay as you go): `gh secret set ANTHROPIC_API_KEY -R OWNER/REPO`, with a spend limit on the key in the Anthropic console. Each run also stops at **max_budget_usd** (default 2).

   If both are set, Claude Code uses the API key.
4. Turn on **Settings, Actions, General, Allow GitHub Actions to create and approve pull requests**. Without it the publish step cannot open the PR. Bot approvals do not count as code-owner approval, so the owner still decides.
5. Create the **factory** label.

## Inputs

| Input | Meaning |
|-------|---------|
| factory_ref | software-factory commit the criteria tool is built from |
| start | shell command that builds and starts the app in the background |
| base_url | URL the criteria paths are relative to |
| ci_workflow | CI workflow file run on the factory branch |
| model | Claude model, default claude-sonnet-5-5 |
| max_budget_usd | spend limit for one agent run, default 2 |

## Limits in Phase 1

- Only API criteria. **UI:** lines are rejected at the gate until a Playwright runner exists.
- Criteria run on a fresh database, so ids start at 1.
- No retries. A failed run is fixed by editing the issue and adding the label again.
