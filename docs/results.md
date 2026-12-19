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

## Findings so far

1. **Harness bugs showed up before agent bugs.** Most failed runs were caused by the pipeline or the provider (unlinked CI, no visibility, quotas), not by the code the agent wrote.
2. **The Gemini free tier cannot run a coding agent.** One ticket needs dozens of requests; the daily quota ran out within minutes on every model tried.
3. **The agent builds exactly what the criteria check.** No run added a transaction ledger or guarded against overflow, because no criterion asked for it. Weak criteria, not the agent, are the limit.
4. **Step code needs the same care as the product.** The first version of "the deposit is refused" counted a 404 as a refusal, so a missing endpoint passed. Running the scenarios against main before the feature existed caught it.
