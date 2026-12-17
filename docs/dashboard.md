# Factory Dashboard

Later phase. Not part of the mini bank. This page is the brief for designing it, for example with Claude Design.

## Purpose

One place for an engineer to see what the factory is doing across all projects: which agent runs on which repo, what it is working on, whether it passed its gates and what it cost.

## Who uses it

The engineer who owns the factory. Checks it a few times a day, or when an alert or PR needs attention.

## Hard rule

Read only. The dashboard shows run records written by the harness (Actions runs, issues, PRs, gate results). It never computes pass or fail itself and agents never write its numbers, so the factory cannot grade itself.

## Screens

1. **Overview**: projects as cards with active runs, runs waiting for a human, failures today, cost today.
2. **Runs list**: every run with project, scenario, ticket, status (running, waiting for human, passed, failed, escalated), attempts, duration, cost. Filter by project, scenario and status.
3. **Run detail**: timeline of steps (gate, agent, action), each with result and reason, acceptance criteria with pass or fail per line, links to the issue, PR and logs.
4. **Needs you**: PRs to review, specs to approve, escalated runs. The main to-do list.
5. **Metrics**: merge rate without human rewrite, retries per ticket, cost and time per ticket, per project and over time.

## Style

Dense and calm, like an engineering tool, not a marketing page. Status by color plus text, never color alone. Light and dark mode.
