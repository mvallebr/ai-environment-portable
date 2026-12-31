# Review packet — reviewer output

The manager creates the reviewer at the **first actual review need** using
`templates/reviewer-brief.md` plus this packet; it does not create the
reviewer at task start or run a standby checklist. If the reviewer exists from
a design/code round, send the new packet/commit to the same worker.

For a Design Grill spec/plan round, use `templates/design-review.md`; the
score/finding/verdict shape here still applies, with the design-specific
validation fields.

Ask the reviewer to return exactly this shape (keep it short):

```text
Score: <0-10> / gate <quality_gate from policy>
Verdict: approve | changes requested | blocked

Acceptance criteria:
- [pass|fail|unverified] <criterion> — evidence

Visual evidence (required for rendered changes; test evidence, not mockups):
- [pass|fail|unverified] <path> — <viewport/theme/state> — before <path>
  / after <path> — covers <changed file/area>
- none: <non-visual change or no runnable surface: why>

Findings (highest severity first; label each):
1. [blocker|major|minor|nit] <file:line> — <problem> — <why it matters> —
   <suggested fix/status>
2. ...

Severity: blocker = must fix before landing; major = should fix before landing;
minor = non-blocking once the responsible worker records the owner's
resolution (fix or accept) in its pane; nit = optional. The owner's accept/fix
decision is a worker question, never a manager landing-form option.

Questions for the responsible worker (owner answers in its pane) or manager
(plan/scope/acceptance only):
- ...

Risks / not verified:
- ...

What I verified:
- <commands/tests read or run (read-only)>
- visual evidence: <screenshot paths checked against the diff; mismatch/missing
  detail>
```

Score below the policy gate means changes requested: the manager sends the
findings to the same coder worker, then requests a re-review from the same
reviewer worker with the new commit. The reviewer is persistent once created;
do not start a fresh standby reviewer for a later round.

For a visual change, the reviewer must confirm the post-change screenshots
exist and match the diff (changed surface, viewport/theme/state, before/after
where applicable). Missing or mismatched visual evidence is a major/blocker
finding and blocks landing approval; a Design Grill mockup does not satisfy it.
This packet feeds the responsible worker's owner question for a finding's
accept/fix, implementation/UX or wording choice, and the manager's landing form
only after that is resolved. Keep severity, `file:line` and risks exact; the
manager's form carries the resolved state as evidence and never offers a
fix-or-accept option for a finding.
