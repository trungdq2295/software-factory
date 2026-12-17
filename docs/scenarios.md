# Scenarios

Index only. Open a scenario file only when working on that scenario. This is a map, not a work queue: pick one only when [plan.md](plan.md) says so.

Status lives here, not in the scenario files: **open**, **in-progress** or **done**. Update it when work starts or finishes.

| # | Scenario | Description | Status |
|---|----------|-------------|--------|
| 1 | [Feature from ticket](scenario/01-feature-from-ticket.md) | Turn a feature ticket into a PR | in-progress |
| 2 | [Bug from ticket](scenario/02-bug-from-ticket.md) | Reproduce a reported bug and fix it | open |
| 3 | [Alert: diagnose and fix](scenario/03-alert-diagnose-and-fix.md) | Find the cause of an alert and open a fix PR | open |
| 4 | [Alert: rollback](scenario/04-alert-rollback.md) | Roll back a bad deploy | open |
| 5 | [Alert: noise](scenario/05-alert-noise.md) | Recognise a false alarm | open |
| 6 | [Post-deploy verification](scenario/06-post-deploy-verification.md) | Watch alerts after a deploy | open |
| 7 | [CI broken on main](scenario/07-ci-broken-on-main.md) | Repair a broken main branch | open |
| 8 | [Flaky test](scenario/08-flaky-test.md) | Fix or quarantine an unstable test | open |
| 9 | [Dependency update](scenario/09-dependency-update.md) | Handle a Dependabot PR | open |
| 10 | [Security vulnerability](scenario/10-security-vulnerability.md) | Assess and patch a vulnerability | open |
| 11 | [Address review comments](scenario/11-address-review-comments.md) | Apply requested changes on a factory PR | open |
| 12 | [Docs drift](scenario/12-docs-drift.md) | Keep docs in line with behaviour | open |
| 13 | [Database migration](scenario/13-database-migration.md) | Ship a schema change safely | open |
| 14 | [Performance regression](scenario/14-performance-regression.md) | Find and fix a slow path | open |
| 15 | [Incident postmortem](scenario/15-incident-postmortem.md) | Draft a postmortem from the incident record | open |
| 16 | [Refactor / tech debt](scenario/16-refactor-tech-debt.md) | Restructure code without changing behaviour | open |
