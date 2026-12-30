# Worker question — direct in the worker pane

Use this when you need a clarification or a routine decision that is not
covered by the task brief. The question belongs in **your own worker pane**;
the owner answers there. Do not send it to the manager for relay.

## Path 1 — `ask` is available (normal for Tern OMP workers)

Call `ask` once with a compact HTML form. Start from
`templates/worker-question-ask.html`, or build the same shape:

```text
Question: <one short, scannable question>
Context:  <one or two lines; why it matters now>
Options:  A — <choice> → <consequence>
          B — <choice> → <consequence>
Notes:    Use + Add note per option.
After:    The answer resumes this worker in the same turn; no push/merge.
```

Rules:

- Put the essential context first; the code snippet, image or Mermaid diagram
  after the options, only when it helps compare them.
- Use 2–4 options with explicit consequences; preselect a recommendation only
  when you actually have one. A date/order choice belongs in the option labels,
  not in prose.
- One question at a time. Do not stack forms; ask the next after the answer.
  For independent yes/no triage (findings, risks), reuse
  `templates/owner-decision-deck.html`; its cards render detail text, images
  and Mermaid, but not tables.
- Keep it short. Do not use `<details>` (it does not collapse in Tern); do not
  put previews inside a `<label>` or a table cell. Local PNG/file/data SVG,
  inline SVG and Mermaid are verified in Tern; use them only when they help.
  For a composite option preview, `scripts/owner-decision-preview.py` can write
  `preview.svg` from a small spec; use that SVG in your worker form, not the
  helper's generated manager form.
- Do not use the manager's owner-decision package; this is a worker question,
  not push/merge/close approval.
- After `ask` returns, continue the same turn and record the answer/decision in
  your completion. Do not repeat the form in the completion.

## Path 2 — `ask` is unavailable

If the tool is not exposed (subagent, non-OMP harness, or a render failure):

- Write a clear, short question in your own pane, with context, 2–4 choices and
  their consequences.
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
manager presents them with the one-question, full-evidence package. Routine
implementation clarifications stay in the worker pane.

## Manager behaviour on a waiting worker

The manager records the worker/pane and may point the owner to the tab in one
line. It must not paste the question, options or answer, and must not answer it
for the owner. Completion notifications still arrive through `--notify-parent`
after the turn.
