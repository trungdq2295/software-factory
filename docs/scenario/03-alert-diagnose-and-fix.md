# Alert: diagnose and fix

- **Trigger**: Grafana alert
- **Agent judgment**: Root cause from evidence bundle, fix

## Flow sketch

1. Code: skip if the same alert already has an open incident.
2. Code: collect alert payload, logs, failed traces, last deploy diff and runbook section.
3. Agent: diagnose and return root cause, evidence references and an action (fix, rollback, escalate or noise).
4. Code: validate the output and route by action.
5. Agent, on fix only: write a failing test that reproduces the bug, then fix it.
6. Code: run the gates and open a PR. Human approves.
7. Code: after deploy, watch the alert, then close or reopen the incident.
