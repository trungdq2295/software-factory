# Using the factory on a repo

Phase 1 is a reusable GitHub Actions workflow, [factory.yml](../.github/workflows/factory.yml). A target repo calls it when an issue gets the **factory** label.

## How a run goes

1. **gate**: the issue author and the person who added the label must both be the repo owner, and the issue must have a valid **Acceptance criteria** section. Otherwise the run comments on the issue and stops. The agent is not called and nothing is spent.
2. **agent**: the chosen agent (see [Agents](#agents)) edits a fresh checkout. This job has a read-only token and cannot push. Its only output is a patch, saved as the **agent** artifact together with the prompt, the agent's raw output and its result.
3. **verify**: a fresh runner applies the patch, starts the app and runs the criteria with the [criteria tool](../cmd/criteria/main.go). A patch that touches `.github/` is rejected.
4. **publish**: pushes the branch `factory/issue-N-run-ID`, runs the repo's own CI workflow on it and opens a PR when CI passes. This is the only job with a write token, and it never runs code the agent wrote.
5. **report**: if any step after the gate fails, a comment on the issue links to the run and shows the criteria results.

The repo owner reviews and merges the PR. The bot opened it, so the owner's code-owner approval counts.

## Adding it to a repo

1. Add a caller workflow, see [mini-bank's](https://github.com/trungdq2295/mini-bank/blob/main/.github/workflows/factory.yml). Pin `uses:` to a software-factory commit SHA and pass the same SHA as **factory_ref**.
2. Add `workflow_dispatch:` to the repo's CI workflow, so the factory can run it on its branch. Pushes made with the workflow token do not start workflows by themselves.
3. Pick an agent with the **agent** input and add its secret, see [Agents](#agents).
4. Turn on **Settings, Actions, General, Allow GitHub Actions to create and approve pull requests**. Without it the publish step cannot open the PR. Bot approvals do not count as code-owner approval, so the owner still decides.
5. Create the **factory** label.

## Inputs

| Input | Meaning |
|-------|---------|
| factory_ref | software-factory commit the criteria tool is built from |
| start | shell command that builds and starts the app in the background |
| base_url | URL the criteria paths are relative to |
| ci_workflow | CI workflow file run on the factory branch |
| agent | script name in `agents/`, default gemini |
| model | model for the agent, empty uses the agent's default |
| max_budget_usd | spend limit for one agent run, default 2, only claude uses it |

## Agents

Each agent is one script in [agents/](../agents). The workflow calls it as `agents/NAME.sh PROMPT_FILE RESULT_FILE` inside a fresh checkout, with **MODEL** and **MAX_BUDGET_USD** in the environment. The script edits the working tree and writes the result file:

```json
{"ok": true, "summary": "what the agent says it did", "turns": 4, "cost_usd": 0.08}
```

**turns** and **cost_usd** are null when the agent does not report them. [contract_test.sh](../agents/contract_test.sh) checks every script against a fake `npx`.

| Agent | Secret | Default model |
|-------|--------|---------------|
| gemini | **GEMINI_API_KEY**, free key from https://aistudio.google.com/apikey. Free-tier prompts may be used by Google to improve its models. | Gemini CLI default |
| claude | **CLAUDE_CODE_OAUTH_TOKEN** from `claude setup-token` (Claude subscription), or **ANTHROPIC_API_KEY** (pay as you go). If both are set, Claude Code uses the API key. | claude-sonnet-5-5 |

To add an agent: add `agents/NAME.sh` that follows the contract, add a case to the contract test, and pass its secret through the agent job in factory.yml.

## Limits in Phase 1

- Only API criteria. **UI:** lines are rejected at the gate until a Playwright runner exists.
- Criteria run on a fresh database, so ids start at 1.
- No retries. A failed run is fixed by editing the issue and adding the label again.
