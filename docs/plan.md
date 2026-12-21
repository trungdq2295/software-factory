# Software Factory: Research Plan

Personal research project. Goal: find out whether an agent "software factory" actually works on a realistic codebase, and whether factory, loop or graph is the right way to build one.

## Mental model

Factory, loop and graph are layers of one system, not competing choices:

- **Factory**: the whole system. Ticket in, deployed and monitored change out, with gates, human checkpoints and metrics.
- **Graph**: how the steps connect (spec, code, test, review), including branches and retry edges.
- **Loop**: how one step works. Act, check, fix, repeat until a check passes.

Hypothesis: topology matters less than **verification**. A simple loop with strong gates beats a fancy graph with weak gates. Add graph nodes only where a different check or a human is needed.

## Design principle

Deterministic shell, agent only at judgment points. Code owns triggers, step order, state, retries, timeouts, permissions, gates and stop conditions. The agent is called only where judgment is needed, gets structured input and returns structured output that code validates. The agent never decides what happens next.

1. **Code gathers context, not the agent.** The harness builds an evidence bundle (logs, traces, recent deploys, runbook section) and hands it over. Same input, more repeatable output, and every run can be replayed for evals.
2. **Agent proposes, code disposes.** Every agent output is a schema-checked decision. Actions such as rollback run in the pipeline, never as commands from the agent.
3. **Record every run.** Input bundle, prompts, output and gate results are stored, so the same case can be rerun with another prompt or model and compared.

The agent itself is never fully deterministic. The harness makes the system deterministic around it: the same failures are always caught by the same gates.

Scenarios the factory should cover, with status, are listed in [scenarios.md](scenarios.md).

## Start simple

GitHub is the harness for the first version. No engine, database or state machine.

```
Issue labelled "factory"
  └─► GitHub Actions workflow
        1. issue has acceptance criteria?             (gate, no: comment and stop)
        2. checkout
        3. Claude Code headless with the issue text   (only agent step)
        4. acceptance criteria pass                   (gate)
        5. existing go test ./... and go vet ./...    (gate, nothing old broke)
        6. pass: open PR    fail: comment on the issue
  └─► human reviews and merges
```

State lives in issue labels, comments and PRs. The run record is the Actions log.

Evidence bundles, output schemas, harness-level retries, stored run records and extra nodes come later. Add one only when a real failure shows it is needed, and write down which failure.

## Acceptance criteria rule

Every ticket must have an **Acceptance criteria** section before the factory touches it.

1. **A human writes the criteria.** The agent must not add, edit or weaken them.
2. **No criteria, no run.** The workflow checks this before calling the agent.
3. **Each criterion must be checkable by code**: an action and its expected result. "Works well" is not a criterion.
4. **Code decides pass or fail, not the agent.** All criteria must pass before a PR is opened.

Format: one line per check, run in order against the built app, so early lines can create the data later lines need.

- **API lines**: an HTTP request, the expected status and an optional `jq` check on the body.
- **UI lines**: start with `UI:` and describe browser steps and what the user must see. They run in Playwright against the real frontend.

```
## Acceptance criteria
- POST /accounts {"owner":"an"} -> 201
- POST /accounts/1/deposits {"amount":100} -> 201
- POST /transfers {"from":1,"to":2,"amount":150} -> 422
- GET /accounts/1 -> 200, .balance == 100
- UI: log in as an, open /transfer, send 150 to account 2 -> sees "Insufficient balance"
- UI: balance still shows 100
```

Background jobs are not covered yet. The repo is public, so the workflow only accepts issues written by the repo owner.

No TDD for the agent. A test the agent writes for its own code only proves that the code matches the agent's understanding. The agent may still add tests, but they never count as proof that the ticket is done.

### Next format: user stories with scenarios

HTTP lines are engineer language. A PM writes "a customer deposits ₫100", not `POST /accounts/1/deposits`. Letting the agent translate the PM's words into checks would bring back the agent grading itself, so the translation must stay deterministic or human-approved.

A ticket becomes a **user story** (the why, context for the agent, never graded) plus **scenarios** in Given/When/Then (the checks):

```
Deposit money

As a customer, I want to deposit money so that I can fund my account.

## Acceptance criteria
Scenario: deposit adds to the balance
  Given a customer "An" with balance ₫100
  When An deposits ₫50
  Then An's balance is ₫150

Scenario: zero or negative amounts are refused
  Given a customer "An" with balance ₫100
  When An deposits ₫0
  Then the deposit is refused
  And An's balance is ₫100
```

Rules:

1. **Step library**: every phrase ("deposits ₫X", "balance is ₫X") is code written once by an engineer, calling the API or driving the UI. The same phrase always runs the same code.
2. **Gate**: every scenario line must match a phrase in the library. An unknown phrase stops the run before the agent is called, like missing criteria do now.
3. **New phrases**: an agent may draft the code for a missing phrase, but only as its own PR that a human reviews. The coding agent never writes or edits steps.
4. **HTTP lines stay** for engineer tickets such as bugs and incidents, where engineers write the criteria.

Research question: how much of a PM's language can a fixed step library cover before it gets in the way.

## Target flow

Where this may end up, not what gets built first.

```
Ticket ─► Spec ─► Code (loop) ─► CI gate ─► Review ─► Deploy ─► Monitor
  ▲         │          │                                          │
  │      docs/ ◄───────┘ (agent reads and updates docs in same PR) │
  └──────────── alert opens a new ticket ◄─────────────────────────┘
```

Human gates: spec approval, PR merge.

## Decisions so far

- **Intake**: GitHub Issues (native trigger for Actions, no webhook glue). Jira Cloud Free (10 users, no time limit) can be added later as a second intake.
- **Language**: Go for the backend, React with TypeScript for the frontend.
- **Docs**: live in `docs/` inside the repo, versioned with the code. Confluence only for human-facing material, never edited in both places.
- **Agents**: Claude Code headless in GitHub Actions, personal Anthropic API key with a spend cap and a max-turns limit per run.
- **Pipeline**: build, test, deploy and monitor are normal CI/CD written once. Agents work inside it.
- **Reusable factory**: the factory is the product. It must not depend on the target project, so it can later run on any repo, including work repos. The target is only a test track and can be swapped.
- **Target project**: a mini bank (accounts, deposits, transfers) with a web UI, in its own monorepo ([trungdq2295/mini-bank](https://github.com/trungdq2295/mini-bank)) with separate frontend and backend folders, built from an almost empty repo by the factory itself. Simple to start, but strict rules (money must add up, no double spend) make shortcuts visible, and it covers every scenario:
  - **Incident alerts**: bot customers run against it all the time, so real errors and alerts happen.
  - **Product scaling**: load tests on transfers catch races and slow paths.
  - **Code scaling**: the codebase grows one ticket at a time, so context problems appear as it gets bigger. Features that touch frontend, backend and database together test changes across modules.
  - **Everything else** (migrations, dependency updates, flaky tests, docs drift) comes naturally as it grows.

## Open questions

1. Deploy target: local Docker/k3d for early phases, free cloud host (Render, Fly.io) once deploy and monitor are under test. Current lean: local first, cloud from Phase 3.
2. Monitoring stack: simple health check first, Grafana Cloud free tier later.

## Phases

Each phase ends with something working and measurable. Review before starting the next.

0. **Starting skeleton** (done, [mini-bank#1](https://github.com/trungdq2295/mini-bank/pull/1)): hand-written mini bank with one backend endpoint, one frontend page, a health check, Postgres, a CI check and short `docs/architecture.md` and `docs/runbook.md`. Just enough for the factory to have something to grow.
1. **Single loop** (done: mini-bank#14 and #20 merged, see [usage.md](usage.md) and [results.md](results.md)): issue labelled `factory` triggers Actions. Workflow rejects issues without acceptance criteria. Agent reads the issue and `docs/` and implements. The workflow then checks the criteria, runs the existing tests and vet, and opens a PR on pass or comments on the issue on fail. Human merges.
2. **Gates and graph nodes** (done: software-factory#17 to #20, proven on mini-bank#24 and the billing tickets): user stories with scenarios and a step library (done: software-factory#11, mini-bank#13, mini-bank#19), a clarify step where the agent asks before building (done: software-factory#15), a fingerprint proving the tested code is the code in the PR, shown as a **factory/acceptance** status that is not required (human PRs never get it), a separate reviewer agent that comments but never approves, one issue comment per run instead of several, and a diff-size limit of 400 changed lines. Tests, vet and lint are left to the repo's own CI, which runs on every factory PR. Added only where Phase 1 failures cluster.
3. **Deploy** (MVP done, mini-bank#40): merge to main builds the images, deploys them into a kind cluster inside the run, and runs a smoke feature against it. The cluster lives for one run only, so this checks the deploy, it is not an environment.
4. **Monitor and close the loop** (MVP: a failed deploy opens an issue labelled alert with the failing scenarios, pods and logs, proven with a planted fault in mini-bank#41; a person writes the factory ticket from it): health and error-rate alerts. An alert opens a new issue with logs and a runbook link, which feeds back into Phase 1.
5. **Measure**: merge rate without human rewrite, retries, cost and time per issue. This is the research output.
6. **Factory dashboard**: a UI for the factory itself. See [dashboard.md](dashboard.md).

## Next step

The deploy MVP is in place. Next: a factory ticket from the first unplanned finding (backend restarts while Postgres starts), then metrics and alert rules, then a long-lived environment if faults nobody planted are wanted. Later: letting the factory act on its own review.
