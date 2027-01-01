# Worker question — direct in the worker pane

Use this when you need a worker-level owner decision not covered by the task
brief: accepting or fixing a review finding within the accepted brief
(including a Minor or Important), an implementation/UX or wording tradeoff, a
Design Grill choice, or a routine clarification. The question belongs in
**your own worker pane**; the owner answers there. Use the harness `ask` tool
for it when available, with the context inside the same form; a chat line or
status note is not a question. If `ask` is unavailable, state the explicit
typed fallback. Do not send it to the manager for relay or into a manager
owner-decision form.

Before asking, check whether **you** can do the dependency. A routine
dependency that you or an infra worker can execute (including work in
`human_infra`/`human_cdk`, key generation, `mcp-publisher publish`, GH
repository metadata or app/API verification) is not owner-gated: do it and
continue. Ask the owner only for a genuine worker-level choice or a true owner
step (identity documents/biometrics or MFA/login only the owner can perform).

## Path 1 — `ask` is available (normal for Tern OMP workers)

Call `ask` once with a compact HTML form. Start from
`templates/worker-question-ask.html`, or build the same shape:

```text
Question: <one short, scannable question>
Context (inside this same ask form): <what/why/current state; what changes now>
Options:  A — <choice> → <consequence>
          B — <choice> → <consequence>
Notes:    Use + Add note per option.
After:    The answer resumes this worker in the same turn; no push/merge.
```

The question, context, options and consequences must all be in the form. A
preceding chat line or completion does not substitute for the in-form context.

Rules:

- Put the essential context first inside the ask form; the code snippet, image
  or Mermaid diagram after the options, only when it helps compare them.
- Use 2–4 options with explicit consequences; preselect a recommendation only
  when you actually have one. A date/order choice belongs in the option labels,
  not in prose.
- One question at a time. Do not stack forms; ask the next after the answer.
  For independent yes/no triage (findings, risks), reuse
  `templates/worker-question-deck.html`; its cards render detail text, images
  and Mermaid, but not tables. Its spec example is
  `examples/worker-question-deck.spec.json`; keep its context inside the deck
  form.
- Keep it short. Do not use `<details>` (it does not collapse in Tern); do not
  put previews inside a `<label>` or a table cell. Local PNG/file/data SVG,
  inline SVG and Mermaid are verified in Tern; use them only when they help.
  For a composite option preview, `scripts/owner-decision-preview.py` can write
  `preview.svg` from a small spec; use that SVG in your worker form, not the
  helper's generated manager form.
- Do not use the manager's owner-decision package; this is a worker-level
  question, not manager-owned push/PR/merge/close or plan/scope/acceptance.
- After `ask` returns, continue the same turn and record the answer/decision in
  your completion. Do not repeat the form in the completion.

## Path 2 — `ask` is unavailable

If the tool is not exposed (subagent, non-OMP harness, or a render failure):

- State the fallback explicitly, then write a clear, short question in your
  own pane, with the context/current state, 2–4 choices and their consequences
  in the same message.
- End the turn and wait for the owner to answer **there**. The owner types into
  this worker's composer; your next turn continues from the answer.
- Do not ask the manager to relay unless this pane cannot be reached at all;
  that is the last resort.

## Boundary with the manager

Stop and report to the manager instead of asking the owner directly when the
question:

- changes scope, plan or acceptance criteria;
- authorizes push, PR, merge, close, cleanup or publication;
- opens/closes an issue or changes the issue's plan.

Those are manager-owned owner decisions (`templates/owner-decision.md`); the
manager presents them with the one-question, full-evidence package. A review
finding's accept/fix, implementation/UX/wording choice and Design Grill choice
stay here unless the answer would change plan/scope/acceptance; then stop and
report before answering.

## Manager behaviour on a waiting worker

The manager records the worker/pane/topic and may point the owner to the tab in
one line. It must not paste the question, options or answer, answer it for the
owner, or fold it into a manager owner-decision form/queue. Completion
notifications still arrive through `--notify-parent` after the turn.
