# Review packet — reviewer output

Ask the reviewer to return exactly this shape (keep it short):

```text
Score: <0-10> / gate <quality_gate from policy>
Verdict: approve | changes requested | blocked

Acceptance criteria:
- [pass|fail|unverified] <criterion> — evidence

Findings (highest severity first):
1. <file:line> — <problem> — <why it matters> — <suggested fix>
2. ...

Questions for the coder/manager:
- ...

Risks / not verified:
- ...

What I verified:
- <commands/tests read or run (read-only)>
```

Score below the policy gate means changes requested: the manager sends the
findings to the same coder worker, then requests a re-review from the same
reviewer worker with the new commit.
