# Using the factory on a repo

Phase 1 is a reusable GitHub Actions workflow, [factory.yml](../.github/workflows/factory.yml). A target repo calls it when an issue gets the **factory** label.

## How a run goes

1. **gate**: the issue author and the person who added the label must both be the repo owner, and the issue must have a valid **Acceptance criteria** section. Otherwise the run comments on the issue and stops. The agent is not called and nothing is spent.
2. **clarify**: the agent reads the issue, the owner's comments on it and the repo, and only decides whether it can build without guessing. Its answer is JSON, checked by [clarify.sh](../agents/clarify.sh): `{"ready": true}` lets the run go on; `{"ready": false, "questions": [...]}` posts the questions on the issue, swaps the **factory** label for **needs-clarification** and stops. Answer in a comment or edit the issue, then add **factory** again. Answers are passed to the next clarify and to the agent. Anything other than valid JSON fails the run. Turn it off with `clarify: false`.
3. **agent**: the chosen agent (see [Agents](#agents)) edits a fresh checkout. This job has a read-only token and cannot push. Its only output is a patch, saved as the **agent** artifact together with the prompt, the agent's raw output and its result.
4. **verify**: a fresh runner applies the patch, starts the app and runs the criteria with the [criteria tool](../cmd/criteria/main.go). A patch that touches `.github/` or the scenario steps, or changes more than 400 lines (added plus deleted), is rejected and the reason shows in the report.
5. **publish**: checks that its commit has exactly the git tree verify tested (the fingerprint), pushes the branch `factory/issue-N-run-ID` and opens the PR as the factory GitHub App. Because an App opened it, the repo's CI runs on the PR as normal and its required checks gate the merge. This is the only job that can write, and it never runs code the agent wrote. It then sets a **factory/acceptance** commit status naming the tested tree. The status is not meant to be a required check, since human PRs never get it. The caller workflow must grant `statuses: write`.
6. **review**: a fresh agent session reads the issue, the diff and the criteria results and lists bugs, gaps and unrequested changes as JSON, checked by [review.sh](../agents/review.sh). The factory posts them as one PR review with event COMMENT. It never approves. A failed review leaves the PR in place.
7. **report**: if the clarify, agent, verify or publish job fails, the run comment is replaced with the failure, the run link and the criteria results.

Each run has one comment on the issue. The gate opens it once the criteria are valid, and every later step edits it: clarify's questions, the agent's live log, the PR link, or the failure. Only a run stopped by the gate posts its own short comment instead.

The repo owner reviews and merges the PR. The App opened it, so the owner's code-owner approval counts. A red CI on the PR shows on the PR itself, not as an issue comment.

## Adding it to a repo

1. Add a caller workflow, see [mini-bank's](https://github.com/trungdq2295/mini-bank/blob/main/.github/workflows/factory.yml). Pin `uses:` to a software-factory commit SHA and pass the same SHA as **factory_ref**.
2. Create the factory GitHub App once, see [GitHub App](#github-app), and install it on the repo.
3. Pick an agent with the **agent** input and add its secret, see [Agents](#agents).
4. Add the App's private key: `gh secret set FACTORY_APP_PRIVATE_KEY -R OWNER/REPO < key.pem`, and pass its Client ID as **app_client_id**.
5. Create the **factory** label.

## Inputs

| Input | Meaning |
|-------|---------|
| factory_ref | software-factory commit the criteria tool is built from |
| start | shell command that builds and starts the app in the background |
| base_url | URL the criteria paths are relative to |
| app_client_id | Client ID of the factory GitHub App |
| scenarios | script in the target repo that runs Given/When/Then scenarios, see [Scenarios](#scenarios), default empty |
| clarify | ask before building, default true |
| agent | script name in `agents/`, default claude |
| model | model for the agent, empty uses the agent's default |
| max_budget_usd | spend limit for one agent run, default 2, only claude uses it |

## GitHub App

PRs opened with the workflow token do not start the repo's CI, so the factory pushes and opens PRs as a GitHub App instead.

1. Open https://github.com/settings/apps/new.
2. Give it a name, any homepage URL, and untick **Webhook, Active**.
3. Repository permissions: **Contents** read and write, **Pull requests** read and write. Nothing else, so it cannot edit workflows.
4. Where can it be installed: **Only on this account**. Create it.
5. Note the **Client ID**, then **Generate a private key** (a .pem file downloads).
6. **Install App**, **Only select repositories**, pick the target repo.

## Scenarios

Criteria come in two formats, picked per ticket:

- **HTTP lines** (`- POST /accounts {...} -> 201`), run by the criteria tool. For engineer tickets.
- **Given/When/Then scenarios** (`Scenario:` lines), for tickets written as user stories. The factory turns the section into a Gherkin feature file and hands it to the repo's **scenarios** script, which owns the step code (mini-bank uses godog, see its `acceptance/`).

The script contract: `SCRIPT FEATURE_FILE` with **BASE_URL** set runs the scenarios and exits 0 when all pass. With **DRY_RUN=1** it only checks that every line matches a step. The gate does the dry run before the agent is called, so an unknown phrase stops the run with a comment that names it.

The agent may not edit the script's folder: verify rejects a patch that touches it, the same as `.github/`.

## Agents

Each agent is one script in [agents/](../agents). The workflow calls it as `agents/NAME.sh PROMPT_FILE RESULT_FILE` inside a fresh checkout, with **MODEL** and **MAX_BUDGET_USD** in the environment. The script edits the working tree and writes the result file:

```json
{"ok": true, "summary": "what the agent says it did", "turns": 4, "cost_usd": 0.08}
```

**turns** and **cost_usd** are null when the agent does not report them. For gemini, **model** may be a comma-separated list. The next model is tried only when the previous one failed without changing any files, for example when Google is overloaded (503) or the free daily quota is used up.

While the agent runs, [progress.sh](../agents/progress.sh) keeps the run comment updated every minute with the last lines of the agent log. The agent job therefore has **issues: write**, and the agent can see that token. [contract_test.sh](../agents/contract_test.sh) checks every script against a fake `npx`.

| Agent | Secret | Default model |
|-------|--------|---------------|
| gemini | **GEMINI_API_KEY**, free key from https://aistudio.google.com/apikey. Free-tier prompts may be used by Google to improve its models. | gemini-3.8-flash, then gemini-3.5-flash-lite |
| claude | **CLAUDE_CODE_OAUTH_TOKEN** from `claude setup-token` (Claude subscription), or **ANTHROPIC_API_KEY** (pay as you go). If both are set, Claude Code uses the API key. | claude-sonnet-5-5 |

To add an agent: add `agents/NAME.sh` that follows the contract, add a case to the contract test, and pass its secret through the agent job in factory.yml.

## Limits in Phase 1

- Only API criteria. **UI:** lines are rejected at the gate until a Playwright runner exists.
- Criteria run on a fresh database, so ids start at 1.
- No retries. A failed run is fixed by editing the issue and adding the label again.
