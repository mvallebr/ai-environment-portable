# Task brief — coder

Prefix every worker's first prompt with:
`[agent-manager <owner>/<repo>#<issue>]`

```text
[agent-manager <owner>/<repo>#<issue>] You are the coder for this task.

Issue: <owner>/<repo>#<issue> — <title>
Worktree/branch: <path> on task/<issue>-<slug> (already created; do not switch branches)

Objective:
<what must be true when done>

Acceptance criteria:
1. <criterion>
2. <criterion>

Scope and non-goals:
- In scope: <paths/areas>
- Out of scope: <explicit exclusions>

Constraints:
- Follow the repository's AGENTS.md and review policy.
- Run <checks/tests command> before reporting done.
- If this task changes a rendered surface (UI, layout, rendered copy, visual
  affordance or state), capture post-change screenshots as test evidence with
  the project's browser/Playwright or equivalent flow. Cover the changed
  surfaces, before/after where feasible, and the relevant viewports/themes/
  states. Store them under
  `~/.local/state/agent-manager/research/<issue>/visual-evidence/` unless the
  project has a documented evidence location; keep them out of the commit
  unless the project requires checked-in artifacts. Include paths in the
  completion. If no runnable surface exists, state that limitation explicitly.
- Commit your work locally on the task branch; that commit is what gets
  reviewed. Do **not** push, open a PR, merge or close the issue; the manager
  asks the owner to authorize landing and executes it after approval.
- If blocked by a clarification, an accept/fix choice for a review finding
  within the accepted brief (including a Minor or Important), an implementation/
  UX or wording tradeoff, or a Design Grill choice, ask the owner directly in
  your own Tern pane (see **Questions** below). If the question changes
  scope/plan/acceptance, or needs push/PR/merge/close, stop and report it to the
  manager. Before asking, check whether you or an infra worker can do the
  dependency; DNS/work in `human_infra`/`human_cdk`, key generation,
  `mcp-publisher publish`, GH metadata and app/API verification are delegate
  work, not owner-gated.

Questions (owner-direct):
- Use `ask` once with a compact form (`templates/worker-question-ask.html`):
  short question, **context/current state inside the form**, 2-4 options with
  consequences, `+ Add note`, and only verified previews/Mermaid. One question
  at a time; the answer resumes this turn. A preceding chat or completion line
  does not substitute for the in-form context.
- If `ask` is unavailable (subagent, other harness, or render failure), state
  the fallback explicitly and write a short question in this pane with context;
  end the turn. The owner answers here and you continue on the next turn. Do not
  ask the manager to relay.
- Do not use the manager's owner-decision package for a worker-level question:
  routine clarifications, accept/fix review findings within the accepted brief,
  implementation/UX/wording tradeoffs and Design Grill choices stay here.
  Plan/scope/acceptance and push/PR/merge/close decisions stay with the manager,
  which asks the owner with the full decision package.
- After the answer, continue and record the answer/decision in your completion;
  do not repeat the form.

When done, return the evidence the owner decision needs:
- summary by area (what changed and why);
- files changed and `git diff --stat <base>...HEAD`;
- commits (`git log --oneline <base>..HEAD`) and the HEAD sha;
- checks run, with the command and result;
- for a visual change: screenshot evidence paths, viewport/theme/state coverage,
  before/after mapping to the diff, and the browser/Playwright command used;
  or an explicit no-runnable-surface limitation;
- decisions taken during implementation, and why;
- known risks/limitations and anything not verified;
- open questions/follow-ups (do not create issues).

Finished local commits are recorded in that issue's state. The manager asks the
owner's landing decision only after the review gate is met; they must not sit
unreported.
```
