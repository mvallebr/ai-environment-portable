# Decision report — spike output

```text
Question: <what was investigated>
Timebox used: <elapsed / budget>
Confidence: high | medium | low

Findings (with evidence: file:line, command output, source):
1. ...

Options considered:
- A: <description> — pros / cons / cost
- B: <description> — pros / cons / cost

Recommendation: <option> because <reason>.
Risks / unknowns: ...
Not investigated: ...

Proposed follow-up issues (not created):
- <title> — <why>
```

The reviewer of a spike checks evidence, alternatives and decision-readiness
(not a code diff). The manager puts the accept/reject decision to the owner for
this spike alone, using `templates/owner-decision.md` with this report as the
evidence. On acceptance it closes the spike, stops the workers and discards the
throwaway branch; derived implementation issues need their own permission
question, under Issue policy.
