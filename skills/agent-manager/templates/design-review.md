# Design review — Design Grill spec and implementation plan

Use this checklist for the reviewer's **design round** after the coder's
Design Grill completion. The deliverable is a spec/plan, not a code diff. The
reviewer stays read-only: read files, specs, mockups and repository history;
run no mutating command, edit, commit, push or issue action. The reviewer is
created **now** if it does not exist yet (not at task start, no standby turn),
using `templates/reviewer-brief.md` plus this checklist; once created, the same
reviewer does the later code rounds.

The manager sends the reviewer:
- the issue and acceptance criteria;
- the spec path (`~/.local/state/agent-manager/research/<issue>/design-spec.md`);
- the mockups/screenshots path and the owner-satisfaction record;
- the repository worktree and the design constraints.

The same reviewer worker does later code rounds with `templates/review-packet.md`;
keep this design round separate and do not ask for a code review yet. If the
reviewer was just created for this design round, its first prompt is the
reviewer brief + this checklist, not a standby checklist.

## Checklist

1. **Owner decisions and consistency.** Every product/UX decision closed by
   the owner is reflected in the spec and mockups. No owner decision is
   silently reopened, invented, or left open. The spec, mockups and plan do
   not contradict each other. A missing product decision is a finding; do not
   resolve it yourself.
2. **Codebase truth / code-claim validation.** Validate every cited path,
   symbol, type, query, component, route, API endpoint, command and behavior
   against the actual repository (read-only). Distinguish existing code from
   correctly marked new code. Cite the exact evidence (`repo/path:line` or a
   read-only command). A design claim the code does not support is a finding.
3. **Acceptance-criteria coverage.** Map every issue AC to a concrete spec
   section, implementation step and test. Mark pass/fail/unverified; identify
   gaps, untestable claims and missing states.
4. **Breakage risk.** Check existing tests, routes, permissions, data
   ownership, public copy, compatibility badges, auth/security boundaries and
   behavior that the plan may change. Look for missing empty/loading/error/
   fallback states, a11y/keyboard behavior, responsive 320–1440, light/dark,
   migration/rollout and regression coverage. Report what existing tests or
   pins must change.
5. **Completeness and no scope creep.** The file map and module/API/query
   contracts must be exact and implementable; the test plan must map to ACs;
   risks, out-of-scope and follow-ups must be explicit. Flag missing
   dependencies/checks, unimplementable assumptions, extra features or scope
   not authorized by the issue/owner.
6. **Mockup fidelity.** The screenshots/mockups show the specified copy,
   states, responsive behavior and light/dark themes; the overflow check is
   reported; the plan does not promise a visual/state the mockups or renderer
   cannot provide.
7. **Prompt/contract quality.** If the spec contains a builder/prompt/
   configuration contract, verify its exact inputs, outputs, invariants and
   tests; no invented commands, flags, endpoints or secrets.
8. **Review readiness.** State whether a coder can implement the reviewed
   spec without new owner decisions. If not, name the missing owner decision
   and send it back through the responsible worker (coder in its tab; manager
   only for plan/scope/acceptance); do not approve on assumptions.

## Gate

Use the `quality_gate` (and the loop limits) from
`skills/review-loop/reviewer-policy.yaml`; this is the same policy source as
code reviews. Do not approve with an unresolved **blocker** or **major**
finding. A design review score below the gate returns the findings to the same
coder worker for a spec/mockup revision round; then the same reviewer re-reviews.
Routine implementation details stay under the coder; product/UX choices within
the accepted design are asked by the coder in its own tab; plan/scope/
acceptance changes go through the manager. A finding that needs an owner
accept/fix choice is a worker question, not a manager landing-form option.

The mockups reviewed here are **design evidence**. They do not satisfy the
post-implementation visual evidence required for landing a visual change; the
later code loop must capture actual changed-surface screenshots and the code
reviewer must verify them against the diff.

## Output packet

Return exactly this shape:

```text
Score: <0-10> / gate <quality_gate from policy>
Verdict: approve | changes requested | blocked

Owner decisions reflected:
- [pass|fail|unverified] <decision> — evidence

Acceptance criteria:
- [pass|fail|unverified] <criterion> — spec/plan/test evidence

Code-claim validation:
- <repo/path:line or spec line> — [exists|new|does not exist] — evidence/read-only command

Breakage risk:
- <risk, existing test/pin/permission/state> — evidence — mitigation/status

Completeness / scope:
- <covered|gap> — <file map/section/test/out-of-scope>

Mockups / responsive / themes:
- <covered|gap> — <screenshot path, width/theme, overflow result>

Findings (highest severity first; label each):
1. [blocker|major|minor|nit] <spec line and/or repo/file:line> — <problem> — <why it matters> — <suggested fix/status>
2. ...

Questions for the coder (owner answers in its tab) or manager (plan/scope/
acceptance only):
- ...

Risks / not verified:
- ...

What I verified (read-only):
- <files, greps, git show/log, commands; no mutations>
```

Do not approve a spec with an open owner decision, an unverified code claim, a
missing AC, or an unresolved blocker/major. After the gate the manager posts
the approved spec to the issue, records it, and asks the owner to authorize
implementation; implementation starts only after that owner decision.
