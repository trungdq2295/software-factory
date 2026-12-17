# Scenarios

Real-world situations the factory should eventually handle. This list is a map, not a work queue: pick one only when the plan says so. Update the status when work starts or finishes so the next session knows where things stand.

Status values: **open** (not started), **in-progress**, **done**.

Every scenario follows the harness shape in [plan.md](plan.md#design-principle): deterministic trigger, evidence gathered by code, agent only at judgment points with schema-checked output, deterministic gates, human approval before merge.

| # | Scenario | Trigger | Agent judgment | Status |
|---|----------|---------|----------------|--------|
| 1 | Feature from ticket | Issue labelled `factory` | Spec from ticket, implement | open |
| 2 | Bug from ticket | Issue labelled `factory` + `bug` | Reproduce with failing test, fix | open |
| 3 | Alert: diagnose and fix | Grafana alert | Root cause from evidence bundle, fix | open |
| 4 | Alert: rollback | Grafana alert after a deploy | Decide rollback vs fix (rollback itself runs in pipeline) | open |
| 5 | Alert: noise | Grafana alert | Classify as noise, suggest alert rule change | open |
| 6 | Post-deploy verification | Deploy finished | None: watch alerts for a fixed window, close or reopen incident | open |
| 7 | CI broken on main | Workflow failure on `main` | Diagnose failure, fix or revert | open |
| 8 | Flaky test | Same test fails then passes on rerun | Find nondeterminism, fix or quarantine | open |
| 9 | Dependency update | Dependabot PR | Read changelog, fix breakage, judge risk | open |
| 10 | Security vulnerability | Dependabot or code scanning alert | Assess reachability, patch | open |
| 11 | Address review comments | Review submitted on a factory PR | Apply requested changes | open |
| 12 | Docs drift | PR changes behaviour without touching `docs/` | Update affected docs | open |
| 13 | Database migration | Ticket needs schema change | Write reversible migration and backfill | open |
| 14 | Performance regression | Latency alert or benchmark diff | Locate slow path from traces/profiles, fix | open |
| 15 | Incident postmortem | Incident closed | Draft postmortem from incident record | open |
| 16 | Refactor / tech debt | Issue labelled `factory` + `refactor` | Restructure with behaviour preserved | open |
