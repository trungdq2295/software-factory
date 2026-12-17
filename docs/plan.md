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

Format: one HTTP request per line, with the expected status and an optional `jq` check on the body. Lines run in order against the built service, so early lines can create the data later lines need.

```
## Acceptance criteria
- POST /v1/categories {"title":"a"} -> 201
- POST /v1/categories {"title":"b"} -> 201
- GET /v1/categories?limit=2 -> 200, length == 2
- GET /v1/categories?limit=-1 -> 400
```

This covers API behaviour only, not UI or background jobs. The repo is public, so the workflow only accepts issues written by the repo owner.

No TDD for the agent. A test the agent writes for its own code only proves that the code matches the agent's understanding. The agent may still add tests, but they never count as proof that the ticket is done.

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
- **Language**: Go.
- **Docs**: live in `docs/` inside the repo, versioned with the code. Confluence only for human-facing material, never edited in both places.
- **Agents**: Claude Code headless in GitHub Actions, personal Anthropic API key with a spend cap and a max-turns limit per run.
- **Pipeline**: build, test, deploy and monitor are normal CI/CD written once. Agents work inside it.
- **Target project**: Miniflux 2.3.6 (Apache 2.0, about 46k lines of Go plus 46k lines of tests, Postgres, health and metrics endpoints), copied into `miniflux/` in this repo. One repo keeps issues, workflow, protection and code together. Not a toy project, because a toy hides what breaks agents on real codebases: context limits, unwritten conventions, cross-module changes, slow or flaky tests.

## Open questions

1. Deploy target: local Docker/k3d for early phases, free cloud host (Render, Fly.io) once deploy and monitor are under test. Current lean: local first, cloud from Phase 3.
2. Monitoring stack: simple health check first, Grafana Cloud free tier later.

## Phases

Each phase ends with something working and measurable. Review before starting the next.

0. **Target codebase**: copy in Miniflux, get its tests and build green, write `docs/architecture.md` and `docs/runbook.md`.
1. **Single loop**: issue labelled `factory` triggers Actions. Workflow rejects issues without acceptance criteria. Agent reads the issue and `docs/` and implements. The workflow then checks the criteria, runs the existing tests and vet, and opens a PR on pass or comments on the issue on fail. Human merges.
2. **Gates and graph nodes**: spec node with approval label, CI gate (tests, vet, lint, diff-size limit), separate reviewer agent. Added only where Phase 1 failures cluster.
3. **Deploy**: merge to main builds an image and deploys it.
4. **Monitor and close the loop**: health and error-rate alerts. An alert opens a new issue with logs and a runbook link, which feeds back into Phase 1.
5. **Measure**: merge rate without human rewrite, retries, cost and time per issue. This is the research output.

## Next step

Agree the Phase 0 detail, then start it in its own PR.
