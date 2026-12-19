# Results

One row per factory run. Costs are what Claude Code reports; on the subscription token they are estimates, not charges.

## mini-bank#3 "Deposit money"

| # | Date | Agent and model | Criteria | Outcome | Agent time | Turns | Cost (est.) | Notes |
|---|------|-----------------|----------|---------|-----------|-------|-------------|-------|
| 1 | 2026-12-19 | claude, claude-sonnet-5-5 | 8 HTTP lines | PR [#5](https://github.com/trungdq2295/mini-bank/pull/5), 8/8 | 56 s | 4 | $0.08 | CI dispatched by the workflow token was not linked to the PR, so the PR stayed blocked until closed and reopened. Fixed by opening PRs as a GitHub App |
| 2 | 2026-12-19 | gemini, CLI default (gemini-2.5-pro) | 8 HTTP lines | cancelled at 10 min | | | free | Repeated 503 "model is currently experiencing high demand" and fetch failures. No progress visible. Led to live progress in the job log |
| 3 | 2026-12-19 | gemini, auto | 8 HTTP lines | failed | 8.5 min | | free | 5.5 min of 503s, a few file reads, then "You have exhausted your daily quota on this model" |
| 4 | 2026-12-19 | gemini, 2.5-flash then 2.5-pro | 8 HTTP lines | failed | 2 s | | free | Both "no longer available to new users". The fallback itself worked |
| 5 | 2026-12-19 | gemini, 3.8-flash then 3.5-flash-lite | 8 HTTP lines | failed | 3 min | | free | 3.8-flash: daily quota gone after 1.5 min. 3.5-flash-lite: quota gone mid-edit, files changed, so no further fallback |
| 6 | 2026-12-19 | claude, claude-sonnet-5-5 | 8 HTTP lines | PR [#12](https://github.com/trungdq2295/mini-bank/pull/12), 8/8 | 57 s | 5 | $0.09 | First PR by trungdq-factory[bot]; CI started on its own |
| 7 | 2026-12-19 | claude, claude-sonnet-5-5 | 2 scenarios, 11 steps | PR [#14](https://github.com/trungdq2295/mini-bank/pull/14), 11/11 | 57 s | 4 | $0.09 | First user-story ticket with Given/When/Then scenarios |

## mini-bank#16 "Refactor the backend into clean architecture"

| # | Date | Agent and model | Criteria | Outcome | Agent time | Turns | Cost (est.) | Notes |
|---|------|-----------------|----------|---------|-----------|-------|-------------|-------|
| 8 | 2026-12-19 | claude, claude-sonnet-5-5 | 2 deposit scenarios (behaviour unchanged) | PR [#17](https://github.com/trungdq2295/mini-bank/pull/17), 2/2, closed | 59 s | 5 | $0.12 | Criteria passed but the layout was not what the owner meant: no cmd/, no repository layer. The ticket did not say, and the agent guessed. Led to the clarify step |
| 9 | 2026-12-19 | claude, claude-sonnet-5-5 | same | clarify asked 5 questions, stopped | 39 s (clarify) | 4 | $0.07 | Questions were good but about business rules (validation, deposit tests), because the ticket used business scenarios for a refactor |
| 10 | 2026-12-19 | claude, claude-sonnet-5-5 | 3 structure rules (cmd, repository, domain) | clarify ready, PR [#20](https://github.com/trungdq2295/mini-bank/pull/20), 3/3, merged | 28 s clarify, 73 s agent | 8 | $0.12 | New phrases read the package graph with go list. Layout matched; names left open by the ticket (api, service) were the agent's choice |

## mini-bank#23 "Withdraw money"

| # | Date | Agent and model | Criteria | Outcome | Agent time | Turns | Cost (est.) | Notes |
|---|------|-----------------|----------|---------|-----------|-------|-------------|-------|
| 11 | 2026-12-19 | claude, claude-sonnet-5-5 | 3 scenarios | PR [#24](https://github.com/trungdq2295/mini-bank/pull/24), merged | 64 s | 6 | $0.11 | First run with all Phase 2 gates: clarify ready, factory/acceptance status on the tested tree, reviewer found nothing, one issue comment, 89 lines |

## Billing service (monorepo, billing/)

| # | Date | Agent and model | Ticket | Outcome | Agent time | Turns | Cost (est.) | Notes |
|---|------|-----------------|--------|---------|-----------|-------|-------------|-------|
| 12 | 2026-12-19 | claude, claude-sonnet-5-5 | [#26](https://github.com/trungdq2295/mini-bank/issues/26) billing skeleton | PR [#27](https://github.com/trungdq2295/mini-bank/pull/27), merged | 108 s | 6 | $0.10 | Reviewer posted 6 findings: no CI for billing, no tests, the service ran CREATE DATABASE itself. The CI gap was in .github/, which the agent may not touch, so it was fixed by hand |
| 13 | 2026-12-19 | claude, claude-sonnet-5-5 | [#29](https://github.com/trungdq2295/mini-bank/issues/29) storage interface, in-memory store | PR [#30](https://github.com/trungdq2295/mini-bank/pull/30), merged | 51 s | 4 | $0.08 | Rules the scenarios cannot check (no CREATE DATABASE, a health test, a compose healthcheck) were followed anyway. Reviewer caught a bug outside the agent's reach: the CI cache path pointed at the deleted go.sum |
| 14 | 2026-12-19 | claude, claude-sonnet-5-5 | [#33](https://github.com/trungdq2295/mini-bank/issues/33) pay a bill | PR [#34](https://github.com/trungdq2295/mini-bank/pull/34), merged | 67 s | 5 | $0.13 | First cross-service ticket: billing charges the bank over HTTP and the scenarios check the bank balance. Reviewer found the double charge risk on its own (withdraw before save, timeout with no key) |
| 15 | 2026-12-19 | claude, claude-sonnet-5-5 | [#36](https://github.com/trungdq2295/mini-bank/issues/36) no double charge | verify failed | 62 s | 6 | $0.09 | Keys were global, so scenario 2 reused scenario 1's key and got another account's payment. The ticket never said a key belongs to one account; the agent took the literal reading |
| 16 | 2026-12-19 | claude, claude-sonnet-5-5 | #36 with keys per account and a two customer scenario | PR [#37](https://github.com/trungdq2295/mini-bank/pull/37), merged | 52 s | 6 | $0.09 | Reviewer posted 6 findings: the lock map grows forever, waits ignore cancellation, no unit tests for the new paths |
| 17 | 2026-12-19 | claude, claude-sonnet-5-5 | [#38](https://github.com/trungdq2295/mini-bank/issues/38) harden idempotency, written from the review of #37 | PR [#39](https://github.com/trungdq2295/mini-bank/pull/39), merged | 67 s | 5 | $0.09 | Scenarios only guard behaviour (they passed on main before the change); the real checks were unit tests in CI and the reviewer. Tests passed 50 runs with -race locally |

## Findings so far

1. **Harness bugs showed up before agent bugs.** Most failed runs were caused by the pipeline or the provider (unlinked CI, no visibility, quotas), not by the code the agent wrote.
2. **The Gemini free tier cannot run a coding agent.** One ticket needs dozens of requests; the daily quota ran out within minutes on every model tried.
3. **The agent builds exactly what the criteria check.** No run added a transaction ledger or guarded against overflow, because no criterion asked for it. Weak criteria, not the agent, are the limit.
4. **Step code needs the same care as the product.** The first version of "the deposit is refused" counted a 404 as a refusal, so a missing endpoint passed. Running the scenarios against main before the feature existed caught it.
5. **An ambiguous ticket gets a guess, not a question.** Run 8 built a valid but unwanted layout. With the clarify step (run 9) the agent asked instead. Asking costs about 30 s and $0.07.
6. **Criteria shape the questions.** Business scenarios on a refactor ticket made the agent ask about business rules. Structure rules (run 10) made the ticket clear enough to need no questions at all.
7. **Structure can be checked by code** when it is phrased as dependency rules over the package graph. What the rules do not name (package names, pkg/) is still the agent's choice and stays with the reviewer.
8. **The reviewer finds what the criteria do not check.** On every billing ticket it raised real issues (missing CI, unsafe DB setup, the double charge risk, an unbounded lock map), some outside the files the agent may edit. The factory cannot act on its own review yet: a person turns findings into a ticket (run 17).
9. **Scenarios share one running stack, so state leaks between them.** Run 15 failed because a key from one scenario was still remembered in the next. That exposed a real gap in the ticket (keys were not scoped to an account), not a test bug.
10. **Hardening tickets need checks other than scenarios.** When behaviour must stay the same, the scenarios pass before and after the change. Unit tests in repo CI and the reviewer carry the weight.
