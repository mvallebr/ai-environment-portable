# Owner decision request — one issue at a time

Use this package when an issue reaches a point that needs the owner's
authority: landing finished work (push, PR with `Closes #N`, merge, close,
worktree cleanup, publish), choosing between landing options, accepting
remaining findings/risks, closing without merge, or a scope change beyond the
worker brief. Routine review findings, implementation details, choices inside
the task brief, and a brief permission to open an issue never use this
package; a permission question follows the manager skill's **Issue policy** and
the same context-first rule.

A worker clarification or routine decision is **not** an owner-decision
request. The worker asks in its own pane (`templates/worker-question.md`); the
owner answers there, and the manager records worker/pane without copying,
asking or answering it. This package is only for manager-owned push/PR/merge/
close, plan/scope/acceptance changes, setup-issue permission, and similar.

## Presentation: context, then form

Before showing the form, state concise context in chat in the owner's
language; the required fields and the context-first rule are in the shared
steering. A bare form/question or only a one-line preamble is not acceptable.

When the harness has a structured HTML form (omp's `ask` in the manager's main
session), the form is the decision request. Put the exact action, compact
context, visual preview, compact comparison table, choices, notes instruction
and consequences **in the form**. Put the full package (commits, diff/files,
all findings, follow-ups, decisions) in the issue comment and ledger; the form
carries the essential evidence and points to that record. Do not paste the
full text package below into chat before the form.

- **Radio form for mutually exclusive options**: land / hold / request changes,
  or A / B / C. Use a composite SVG preview above the choices, a compact
  facts table, radio options with `+ Add note`, and the hold/change
  consequences. Each option's preview must be understandable without reading
  the full package.
- **Booldeck only for independent yes/no triage**: one card per finding or
  risk, with a short question and detail text, optionally with an image or
  Mermaid diagram. Do not rely on tables inside deck cards; verify the
  renderer. It is not a one-of choice and cannot mix with other controls; use
  the radio form for A-vs-B, landing approval, or anything with a third
  "request changes" path.
- **Templates**: `templates/owner-decision-ask.html` (radio form) and
  `templates/owner-decision-deck.html` (booldeck). The optional helper
  `scripts/owner-decision-preview.py` generates both the form and a
  composite SVG preview from a JSON spec; prefer it for consistency.
- **Do not assume the renderer supports a visual.** Verify its limits through
  the adapter; a renderer may flatten collapsible details or reduce images
  inside labels/table cells to `alt`. Place previews in their own block, keep
  the text fallback, and link the adapter's verified guide when one exists.
- **Fallbacks**: a composite SVG or Mermaid diagram, a compact text table, or
  the text package below. If a visual is not available, say so and keep the
  same decision content. Never claim a screenshot, SVG, Mermaid or collapsible
  section rendered when it did not.

The form may compress the presentation, but it must still carry the exact
action, checks and review evidence, remaining findings by severity with
`file:line`, known risks, decisions already taken, and what approval, hold or
changes cause. If a field cannot fit, the issue comment must carry it and the
form must point there.

### Form helper

```sh
python3 <skill>/scripts/owner-decision-preview.py SPEC.json \
  --cwd ~/git/gestor \
  --out-dir ~/git/gestor/decision-previews/<issue> \
  --theme dark
```

It writes `form.html` and `preview.svg`, does not call `ask`, and does not
prove the form rendered. Read `form.html` and pass it as `ask`'s `html`. Spec
fields: `issue`, `title`, `ask`, `context`, `areas`, `evidence`, `options`
(`value`, `label`, `summary`, `recommended`, `screenshot`, `facts`, `effect`,
`tone`), `findings`, `risks`, `decisions`, `if_hold`, `if_changes`, `mermaid`,
`full_evidence`. For a deck use `"mode":"deck"`, `cards` (`name`, `question`,
`image`, `mermaid`, `facts`, `detail`) and optional `yes_label`/`no_label`.
See `examples/owner-decision.spec.json`,
`examples/owner-decision-deck.spec.json` and the before/after example.

## Rules

- Ask **one issue only**, in the turn that issue reaches the decision point.
  If another request is already awaiting an answer, queue this one; name only
  the queued issue ids (a status, not a list of asks) and ask it next — oldest
  first — as soon as the previous decision is resolved. A later decision for
  the same issue is a new request with new evidence, asked only after the
  previous one is resolved.
- Never combine several issues into a numbered "approvals pending" list, a
  shared yes/no, or a single "ok". Status reports may summarize several issues;
  decision requests may not.
- Collect the evidence first: the coder completion report, the reviewer packet,
  the commit/diff, check output and known risks. Never ask with placeholders
  (`<sha>`, "checks passed") or missing findings.
- The decision is the owner's; execution belongs to the manager and workers
  after approval. Never phrase the ask as the owner pushing, opening or
  merging the PR, closing the issue, cleaning the worktree or publishing.
- If the answer is ambiguous or changes the action, restate the exact action
  you will take and ask one clarification for that issue before executing.
- Record the ask and answer in `templates/issue-state.md`; never send a second
  request for the same issue while the first is unanswered.

## Durable/fallback text package

Use this package in the issue comment, or when no structured form renderer is
available. Do not paste it into chat when the form is available.

```text
Decision request — <owner>/<repo>#<issue> — <title> (one issue only)

What was done, by area:
- <area>: <change and outcome>
- ...

Evidence:
- Branch: `task/<issue>-<slug>` (base `<base>`), worktree `<path>`
- PR: #<n> <url> | not opened yet
- Head: `<sha>`
- Commits: `<sha>` <subject>; ...
- Diff: <N files, +A/−D>; files: <path>, <path>, ...
- Checks: `<command>` — <result and evidence>; not run: <why>
- Review rounds: R<N> <reviewer/model> score <x>/<gate> <verdict>; ...
- Findings remaining: [blocker|major|minor|nit] `<file:line>` — <problem> —
  <status>; none
- Risks/limitations: <known risk or unverified surface>; none
- Decisions taken during implementation: <decision — why>; none
- Follow-ups (not created): <title — why>; none

Decision needed: <one exact action for this issue, phrased as authorization
for the manager/workers, e.g. "authorize me to push <sha> to
task/<issue>-<slug>, open the PR with Closes #N, merge it into <base>, close
the issue and remove the worktree after merge">
Recommendation: <option — reason> (optional)
Options: A <recommended landing> | B push + PR only | C hold | D request
changes | E close without merge — include only real alternatives.

If you approve: <the manager/workers execute the approved actions in order,
verify them, update the issue/ledger and report the result; write the close
report only when the issue actually lands>
If you hold: <no push, PR, merge or close; the issue stays waiting-owner with
the branch and commits untouched; workers <keep warm/stop>; other issues keep
working>
If you want changes: <findings go to the coder, a new commit is reviewed, and
the landing request is asked again with the new evidence; nothing lands now>

The decision is yours; the manager and workers execute it after approval. You
do not run git push, open or merge the PR, close the issue or clean up.
```

Scale the evidence to the issue, but never omit a field that could change the
decision. Put the concise context and then the form in the manager chat; keep
the durable copy in the issue state. A hold is a decision and is recorded like one.
