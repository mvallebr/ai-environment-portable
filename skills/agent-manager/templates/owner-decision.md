# Owner decision request — one issue at a time

Use this package only for manager-owned actions the manager executes: landing
finished work (push, PR with `Closes #N`, merge, close, worktree cleanup,
publish), choosing between landing options, closing without merge, a plan/
scope/acceptance change beyond the worker brief, setup-issue permission, or
quota/429 recovery. A brief permission to open an issue follows the manager
skill's **Issue policy** and the same self-contained ask rule.

**Ask path:** present this request through one self-contained harness `ask`
form in the manager's main session. The form itself must carry the concise
decision context (problem, current state/facts, why now, options and
tradeoffs); a brief chat preamble is optional/secondary, not a substitute. A
status line, chat question, issue comment or "pending owner-gated" item is not
a decision request. If this harness has no working `ask` path, state the
explicit typed fallback and ask in the manager pane; do not silently defer.
Ask immediately when the issue reaches the decision point, one issue/question;
never hold it for a later status report.

### Delegability check (do this before asking)

Can the manager, the responsible worker, a persistent infra worker,
`human_infra` or `human_cdk` execute the dependency? **Delegate-first:**

- **Delegate work:** DNS/work in `human_infra`/`human_cdk`, key generation,
  `mcp-publisher publish`, GH repository metadata, app/API verification, and
  routine repo operations.
- **Owner-gated only:** identity documents/biometrics, MFA/login the owner must
  perform, and manager-owned push/PR/merge/close/publish **approval** decisions.
  Execution of an approved publish/push remains manager/worker work.
- **Neither:** a real dependency that can be assigned or run by a worker is not
  a pending owner item. Assign it and keep the loop moving.
- If the answer is a genuine owner step, ask now through `ask` with the
  decision context inside the form; do not report it later as "pending
  owner-gated".

### Landing PR requirement (do this before asking landing)

A landing/merge decision carries the **PR URL**: the owner inspects the PR
before answering. When the review gate and checks are met and the work is ready
to land:

1. **PR must exist.** Push the branch and open the PR (body `Closes #N`),
   unmerged, before the landing form is written. Do it under an earlier
   explicit push+PR authorization for that exact commit, or ask that early
   authorization **alone** first — one issue, one question, push+PR only. Never
   fold merge, close or cleanup into that early ask; they are the later landing
   decision.
2. **Put the URL in the form.** The `PR` evidence row carries
   `#<n> https://<host>/<repo>/pull/<n>` and the rendered form shows it above
   the choices. Confirm the PR contains the reviewed head commit.
3. **No PR yet is explicit.** If no PR can exist yet, the row reads
   `not opened yet — <reason>` with the concrete blocker (remote rejects the
   branch, local-only close/cleanup decision, no remote to push to). A bare "no
   PR", "pending" or `TBD` is not acceptable and the helper's `--check` fails it.

Review findings (including a Minor or Important) whose accept/fix is within the
accepted brief, implementation/UX or wording tradeoffs, Design Grill choices
and routine clarifications are **worker-level decisions**. The responsible
worker asks the owner directly in its own pane (`templates/worker-question.md`);
the owner answers there, and the manager records worker/pane/topic without
copying, asking or answering it. This manager form must not include a "fix now
or accept" option or any other worker-level sub-decision. If a finding choice
is still open, the issue has not reached the manager's landing decision point;
route it to the responsible worker first. A finding choice that would change
plan/scope/acceptance is a manager-owned exception, asked explicitly - never
smuggled in as finding triage.

For a **visual change** (UI, layout, rendered copy, a visible affordance or
any rendered surface), this request must carry post-change screenshots as
**test evidence**: ideally before/after, plus the relevant viewports, themes and
states, with paths/links in the form and in the issue comment. Prose alone is
not acceptable. A composite preview or a Design Grill mockup does not replace
the implemented-change screenshots. If no runnable surface exists, state that
limitation explicitly instead of silently omitting the visual evidence.

## Presentation: self-contained ask form

The ask form is the decision request and must be self-contained. Put the
concise decision context inside the form in the owner's language: the problem/
issue, current state and facts, why the decision is needed now, options and
their tradeoffs. A brief chat preamble is optional/secondary; it never
substitutes for the in-form context. A form without that context is not
acceptable.

When the harness has a structured HTML form (omp's `ask` in the manager's main
session), the form is the decision request. Put the exact action, decision
context, visual preview, compact comparison table, choices, notes instruction
and consequences **in the form**. Put the full package (commits, diff/files,
all findings, follow-ups, decisions) in the issue comment and ledger; the form
carries the essential evidence and points to that record. Do not paste the
full text package below into chat before the form.

### Pre-ask checklist (mandatory)

Run this before **any** owner-decision form or text package:

1. **Decision context inside the form.** In the owner's language, put what the
   issue is, the current facts/state, why the decision is needed now, the
   exact action requested, and the compact option/tradeoff summary inside the
   ask form. A brief chat preamble is optional; a contextless form is a blocker.
2. **Issue record ready.** The issue comment/state has the full package and a
   link/reference; the form points to it.
3. **Required fields.** `issue`, `title`, `ask`, `chat_context`, `context`,
   `areas`, `evidence`, `options`, `findings`, `risks`, `decisions`, `if_hold`,
   `if_changes`, `full_evidence`, `visual_required` and the visual evidence or
   explicit no-runnable-surface note are present.
4. **Evidence labels.** The `evidence` rows include **Branch, Head, Commits,
   Diff (stat/files), Checks, Review (rounds/scores), Issue, PR** — PR as the
   URL of the open PR, or `not opened yet — <reason>` only when no PR can exist
   yet (`--check` rejects a missing PR row or one with neither value); findings
   use severity and `file:line`; no placeholders like `<sha>` or `TODO`.
5. **Validate the spec.** Prefer the helper and run `--check` before
   generating the form; a missing field must block the ask, not be omitted by
   hand.
6. **Inspect the form.** Use the helper's `form.html`; no simple decision is
   wrapped in `<fieldset>` tabs, no `<details>` is used as a hiding device,
   images are block-level (never in labels/table cells), and the rendered form
   is verified against the adapter's limits.
7. **Visual evidence.** For a rendered change, include actual post-change
   screenshots as test evidence, with before/after where feasible and
   viewport/theme/state labels; a no-runnable-surface limitation must be explicit.
   The composite preview and Design Grill mockups do not count.

- **Radio form for mutually exclusive options**: land / hold / request changes,
  or A / B / C. Use a composite SVG preview above the choices, a compact
  facts table, radio options with `+ Add note`, and the hold/change
  consequences. Each option's preview must be understandable without reading
  the full package.
- **Visual change evidence**: use block-level `<img>` elements (never inside a
  `<label>` or table cell) for the actual modified surfaces. Pair before/after
  where feasible, label viewport/theme/state, keep the local paths/links in the
  issue comment, and do not substitute the composite option preview or a mockup
  for this. Fill `visual_required`, `visual_evidence` or the explicit
  `visual_evidence_note` in the helper/form.
- **Booldeck is a worker-question format, not this manager form.** Findings,
  implementation/UX choices, and independent triage are asked by the
  responsible worker in its pane (`templates/worker-question.md`,
  `templates/worker-question-deck.html`). Do not use a booldeck in a manager
  owner-decision; use the radio form for the one manager-owned action.
- **Templates**: `templates/owner-decision-ask.html` (radio form for this
  manager decision). `templates/worker-question-deck.html` (booldeck) is for
  worker questions, not this form. The optional helper
  `scripts/owner-decision-preview.py` generates the manager radio form and a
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
`file:line`, visual-change evidence (screenshots/paths or the explicit
no-runnable-surface limitation), known risks, decisions already taken, and what
approval, hold or changes cause. If a field cannot fit, the issue comment must
carry it and the form must point there. The findings list is evidence, not a
choice: an unresolved worker-level finding or tradeoff must be resolved by the
responsible worker before this form; never add fix-or-accept radio/deck options.

### Form helper

```sh
python3 <skill>/scripts/owner-decision-preview.py SPEC.json \
  --cwd ~/git/gestor \
  --out-dir ~/git/gestor/decision-previews/<issue> \
  --theme dark
```

Validate the spec without writing a form:

```sh
python3 <skill>/scripts/owner-decision-preview.py SPEC.json --check
```

Generate the form only after `--check` passes:

```sh
python3 <skill>/scripts/owner-decision-preview.py SPEC.json \
  --cwd ~/git/gestor \
  --out-dir ~/git/gestor/decision-previews/<issue> \
  --theme dark
```

It writes `form.html` and `preview.svg`, does not call `ask`, and does not
prove the form rendered. Read `form.html` and pass it as `ask`'s `html`.
Required spec fields are `issue`, `title`, `ask`, `chat_context` (the full
decision context rendered inside the form), `context` (compact facts/state),
`areas`, `evidence`, `options`
(`value`, `label`, `summary`, `recommended`, `screenshot`, `facts`, `effect`,
`tone`), `findings` (`[]` when none), `risks`, `decisions`, `if_hold`,
`if_changes`, `mermaid` (optional), `full_evidence`, `visual_required`
(boolean; required), `visual_evidence` (a list of
`{label, path, before, after, viewport, theme, state, note}` entries) and
`visual_evidence_note` (the explicit non-visual/no-runnable-surface reason).
The `evidence` rows must carry the labels **Branch, Head, Commits, Diff,
Checks, Review, Issue, PR**; the PR value is the open PR's URL (or the explicit
`not opened yet — <reason>` when none can exist yet), rendered as the form's
`PR` line above the preview and kept out of the evidence table. The
`chat_context` is rendered as the form's `Contexto`
block; the helper must put it in `form.html`. The `findings` list is evidence
only; an open worker-level finding means no manager form yet. For a worker
question deck use `"mode":"deck"` with `templates/worker-question-deck.html`;
do not use that mode for this manager form. See
`examples/owner-decision.spec.json` and the manager before/after example; the
worker deck spec/example are `examples/worker-question-deck.spec.json` and
`examples/worker-question-before-after.md`.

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
  (`<sha>`, "checks passed") or missing findings. For a visual change, require
  the coder's post-change screenshots, the reviewer's verification against the
  diff, paths/links, viewport/theme/state coverage, and before/after where
  feasible; if no runnable surface, require the explicit limitation. If an
  unresolved worker-level finding or tradeoff remains, do not ask this form;
  route it to the responsible worker first.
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
- PR: #<n> <url> (open, head `<sha>`, `Closes #N`) | not opened yet — <reason
  why no PR can exist yet>
- Head: `<sha>`
- Commits: `<sha>` <subject>; ...
- Diff: <N files, +A/−D>; files: <path>, <path>, ...
- Checks: `<command>` — <result and evidence>; not run: <why>
- Visual evidence: <for a visual change: paths/links, before/after,
  viewport/theme/state, reviewer verified against `<sha>` | not applicable:
  non-visual/no runnable surface — reason>
- Review rounds: R<N> <reviewer/model> score <x>/<gate> <verdict>; ...
- Findings remaining (evidence; no fix/accept option): [blocker|major|minor|
  nit] `<file:line>` — <problem> — <status: fixed | accepted by owner in
  worker tab | resolved | blocking>; none
- Risks/limitations: <known risk or unverified surface>; none
- Decisions taken during implementation: <decision — why>; none
- Follow-ups (not created): <title — why>; none

Decision needed: <one exact action for this issue, phrased as authorization
for the manager/workers, e.g. "authorize me to merge PR #<n> (<url>), close
the issue and remove the worktree after merge">. When the PR does not exist
yet, the first ask is that early push + open-PR authorization alone, and this
landing package is asked afterwards with the PR URL.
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
the durable copy in the issue state. The findings line is evidence; if an
accept/fix finding choice is still open, the responsible worker asks it in its
pane before this package is used. For a visual change, attach the actual
post-change screenshots or an explicit no-runnable-surface limitation; never
replace them with prose. A hold is a decision and is recorded like one.
