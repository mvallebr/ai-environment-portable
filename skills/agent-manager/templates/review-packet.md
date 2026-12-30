# Review packet — reviewer output

For a Design Grill spec/plan round, use `templates/design-review.md`; the
score/finding/verdict shape here still applies, with the design-specific
validation fields.

Ask the reviewer to return exactly this shape (keep it short):

```text
Score: <0-10> / gate <quality_gate from policy>
Verdict: approve | changes requested | blocked

Acceptance criteria:
- [pass|fail|unverified] <criterion> — evidence

Findings (highest severity first; label each):
1. [blocker|major|minor|nit] <file:line> — <problem> — <why it matters> —
   <suggested fix/status>
2. ...

Severity: blocker = must fix before landing; major = should fix before landing;
minor = acceptable if the owner accepts it; nit = optional.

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

This packet feeds `templates/owner-decision.md`: keep severity, `file:line`
and risks exact so the manager can put them in front of the owner without
rewriting or dropping findings.
