# Tern ask-form rendering — verified capabilities, limits and fallbacks

This is the Tern-specific evidence for owner-decision and worker-question
ask forms. The shared rules are in `skills/agent-manager/SKILL.md`, the
templates and `docs/tern-worker-questions.md`; Tern details stay here and in
`skills/agent-manager/adapters/tern.md`.

Verified on 2026-12-30 against **Tern 1.0.7 (e66a2e0)** and **omp 19.9.0** on
this workstation. A main OMP session and real `tern-delegate` worker panes
rendered HTML forms with omp's `ask` tool; Tern displayed the form in the
session's native surface/dock. All test data was synthetic (`owner/repo#123`/
`#124`).

## Where the form runs

- OMP's `ask` form opens in the pane of whichever OMP session calls it: the
  manager's main session for manager-owned decisions, or a worker's own
  child-tab pane for worker questions.
- `tern-delegate` adds an explicit `--tools` list only for restricted workers
  (`--readonly` or `--no-subagents`). An **unrestricted OMP worker** gets OMP's
  default tools, including `ask`. Verified live with a real `tern-delegate`
  worker (`tern process` showed no `--tools`): its form opened in the worker
  pane, the owner clicked B + Submit, the worker received `{"path":"b"}` and
  resumed.
- Patch `0004-omp-worker-ask.patch` adds `ask` to both restricted lists:
  `read,grep,glob,ask` for `--readonly`, and
  `read,edit,write,bash,grep,glob,ask` for `--no-subagents`. Verified live with
  real workers in both modes.
- A worker launched before 0004 keeps its frozen launch tool list. A worker
  launched **before** 0004 with `--no-subagents`/`--readonly` cannot ask until
  it is stopped and recreated with the handoff. The earlier `ask-render-test`
  was a real `tern-delegate` worker restricted this way, **not** a subagent;
  its blocked completion was the old tool list, not a renderer limit.
- The manager does not relay a worker question. The owner focuses the worker
  tab and answers there; the manager receives the completion after the turn
  via `--notify-parent`, not when the form opens.

## What renders in a Tern form

Observed live in the Tern pane. "Live" means the form was open and
`tern ctl tree`/`tern ctl dump` inspected it after focusing the test block;
`tern capture --surfaces` was used for text, not as the proof for images.

| Form feature | Observed result in Tern |
| --- | --- |
| `<h1>`, `<p>`, `<strong>`, `<code>`, lists | Normal native text; inline code is a code span. |
| Radio group, `Other…`, `+ Add note` | Rendered; notes can be attached to each option. |
| `<table>` | Rendered as text rows; a compact comparison table fits. |
| `<img src>` outside a label and outside a table cell | Actual Tern image node (`div.sf.sf-image.sf-clip.sf-zoom`); click to zoom. A local 1201×1083 PNG was clipped/zoomed into a 2175×224 band in the form column. |
| Local screenshot block (helper: label paragraph, then a separate `<img>`) | The local PNG rendered as a Tern `sf-image` with `img.sf-img-frame`; a 301×160 placement was observed. |
| Inline `<svg>` | Actual Tern image node with `svg.sf-img-svg` (tested 360×84). |
| Generated composite SVG (the helper's `preview.svg`) | Actual Tern image (`div.sf.sf-image` with `svg.sf-img-svg`); tested 740×224, width grows with option count and text renders at native size. |
| `<img>` to a local SVG file or a `data:` SVG URI | Actual Tern image (`svg.sf-img-svg`, 320×120 and 320×80). |
| `http(s)` image | Fetch observed (`GET … 200` on a local server); the form showed `loading…` and no image node was observed before it closed. Not confirmed for rendering; use a local file/SVG. |
| `<pre class="mermaid">` | Native `figure.mfig` with `mfig-body.mfig-zoom.mmd.turns`, an SVG diagram and `Source`/`Copy`/`Open` buttons. Tested in a normal form and a booldeck card. |
| `<booldeck>` cards | Tern swipe deck: card count, `Sim`/`Não`/`Skip` sides, note button (`✎`), pips, pointer/throw actions. |
| Card detail paragraph | Rendered as card text after the question (tested with severity/location/effect lines). |
| Table inside a booldeck card | **Not rendered** in the Tern deck (a table probe/placeholder appears); use a detail paragraph instead. |
| PNG inside a booldeck card | Actual `<img class="sf-img-frame">` on the card face (tested 420×340). |
| Mermaid inside a booldeck card | Actual `figure.mfig` on the card face. |
| `<details><summary>` | **Not supported as a disclosure.** The summary and body both render as ordinary text; no `details`/`summary` node in the tree. |
| `<img>` inside a table cell | Falls back to its `alt` text in the option row; no image node. |
| `<img>` inside a `<label>` | Documented by `ask` as `alt`-only; not separately exercised because the workflow never puts a preview there. |

The form surface is in the session's dock. `tern capture <block> --surfaces`
can show some text but is not the complete form; use `tern ctl tree` (and
`dump`) after `tern focus <block>` for images, diagrams and controls. For a
worker question, focus the worker pane; for a manager-owned decision, focus the
manager pane. Wait for image loading: a capture can show `loading…` before the
`sf-image` node exists.

### Image transport

The observed form uses **Tern's native surface protocol** (`sf-image` /
`svg.sf-img-svg`), not Kitty graphics or sixel. `KITTY_*` variables in the
shell do not change this path. In a plain OMP TUI outside Tern, `ask` images
follow the TUI's terminal image protocol (Kitty/sixel/fallback); that path was
not tested here. No terminal-image configuration is required for the Tern
manager path.

## Path rules verified

- `ask` resolves a relative image path against the **ask session's cwd**. The
  manager runs at `~/git/gestor`; a worker runs in its own worktree. A relative
  `preview.png` and an absolute `file:///…` URL both rendered. Put a worker's
  previews in its worktree (or use an absolute `file://`), not in the manager's
  path.
- The helper writes image URLs as absolute `file://` URLs, so a generated form
  does not depend on a cwd. Keep previews under
  `~/git/gestor/decision-previews/<issue>/` and clean them with the issue.
- `data:` SVG URIs render. An `http(s)` PNG test reached the local server
  (`GET /preview.png 200`), but the live form showed `loading…` for the three
  images and no image node was observed before the form closed. The test was
  model-mediated, so remote rendering is **not confirmed**; prefer local files
  or an inline SVG for previews.
- Images are limited to 10 MiB each; PNG, JPEG, GIF, WebP and SVG. A failed
  load shows the `alt` text and the reason.
- Put previews in their own block (`<p><img…></p>`), before the choice list.
  Do not put them inside `<label>` or a table cell; those become `alt` text.
- Mermaid source is passed as raw `<pre class="mermaid">` text; escaping `>` breaks
  arrows such as `-->`. Keep the diagram source free of `<`/`&` (or verify the
  escaped form); the helper writes it raw.

## Limits and fallback

1. **No collapsible details.** `<details>` is flattened. Put the full record
   (commits, diff/files, full findings, follow-ups, decisions) in the issue
   comment and keep only the essential evidence in the form. Do not use
   `<details>` to hide a wall.
2. **No per-choice image in a radio label/table cell.** Use a composite SVG
   preview above the radio list or optional screenshot blocks. A booldeck is a
   worker-question format, not a manager owner-decision; the manager uses the
   radio form for one landing/scope action. The verified composite SVG
   (`740×224`) renders natively with its text at native size.
3. **Booldeck is yes/no per card, not a one-of choice.** Use it in a worker's
   own pane for independent worker-level triage (findings/risks, within the
   accepted brief); use the radio form for mutually exclusive options such as
   land/hold/request changes or a worker's A-vs-B. Card images and Mermaid
   render; **tables inside deck cards do not** in Tern—put the facts in a detail
   paragraph or the issue comment.
4. **Form fieldsets:** the `ask` documentation says two or more top-level
   `<fieldset>` elements become tabs plus a Review tab. Not tested here; avoid
   fieldsets for a simple decision, and do not rely on custom tab behavior. The
   owner-decision helper runs `--check` on the spec and its generated forms do
   not use fieldsets; a missing required field fails before a form is written.
5. **Remote images / other terminals:** an HTTP fetch was observed, but its
   rendered image was not; treat remote rendering as unverified. Use a local
   SVG/Mermaid/table and the alt text when in doubt. Never claim a visual
   rendered when only the parser accepted the markup.
6. **No screenshot command for a live pane.** Tern has `tern shot` for
   offscreen scenarios, not a one-command screenshot of a live form. For a
   web-page screenshot, use the existing chrome-control/chrome-devtools path
   and save it under `decision-previews/`; for the form itself, inspect
   `tern ctl tree` and use the synthetic SVG preview in the repo example.

## Upstream changes that would remove the limits

- A collapsible `<details>/<summary>` in the ask form would need a disclosure
  component in omp's `HtmlFormDialog`/Tern form renderer; not implemented and
  not presented as available.
- A table inside a Tern booldeck card would need the deck renderer to keep
  table nodes on the card face; it currently leaves a probe/placeholder. Use a
  detail paragraph; not implemented.
- Images inside radio labels/table cells would need the choice/table renderer
  to keep image nodes rather than reducing them to `alt`; not implemented.
- A live-pane screenshot command would need a Tern feature; the current setup
  uses `tern shot` for scenarios and `tern ctl tree` for live verification.

## Reproduce

Generate the compact form and preview from the example spec:

```sh
cd ~/git/gestor
python3 ~/.omp/agent/skills/agent-manager/scripts/owner-decision-preview.py \
  ~/ai-environment-portable/skills/agent-manager/examples/owner-decision.spec.json \
  --cwd ~/git/gestor \
  --out-dir ~/git/gestor/decision-previews/demo-123 \
  --theme dark
# writes form.html and preview.svg
```

Do **not** use a tern-delegate worker for this test: its `--tools` list excludes
ask. Use a disposable main OMP tab in an existing Tern session (or the manager's
own `ask`):

```sh
tern new tab Default --cwd ~/git/gestor -- \
  omp --tools read,ask --no-context-files --no-rules --no-extensions \
      --no-skills --no-lsp --no-session
# Use an existing session (Default here); the disposable tab is closed at the end.
# use the printed block id
tern send <block> text "Read /home/<you>/git/gestor/decision-previews/demo-123/form.html and call ask exactly once with html set to its exact content. Do not edit."
tern send <block> keys Enter
tern capture <block> --surfaces --html   # text may show loading
tern focus <block>                       # required for ctl to see the dock
tern ctl tree | jq '.. | objects | select(.tag? == "svg" or ((.class? // "")|test("sf-image|sf-img|mfig")))'
tern close <block>
```

Manager-owned owner-decision forms are opened by the manager itself with
`ask`; worker questions are opened by the worker in its own pane. No test tab
is needed for either. The manager form must be self-contained: it carries the
concise decision context (what the issue/problem is, current facts/state, why
the decision is needed now, options/tradeoffs) inside the form. A brief chat
preamble is optional/secondary and not a substitute; a contextless form or a
chat-only context is not acceptable. The form also carries the essential
evidence; the worker form needs no manager message and must carry its own
question, context, options and consequences inside the form.

## Observed vs inferred vs not tested

- **Observed live:** text/headings/tables; radio/Other/+ Add note; PNG/SVG
  images outside labels and table cells; a local screenshot block; inline SVG;
  generated composite SVG; Mermaid; booldeck card image and Mermaid;
  `<details>` flattening; table-cell image alt fallback; native
  `sf-image`/`mfig` nodes; an unrestricted worker form; a `--readonly` worker
  form after 0004; a `--no-subagents` worker form after 0004; direct owner
  B+Submit answers returning `{"path":"b"}` to the worker.
- **Historical:** the pre-0004 `ask-render-test` was a real worker restricted
  with `--no-subagents`/`--readonly`; its tool list had no ask.
- **Inferred/documented:** image-in-label alt-only; remote image timeout and
  formats; fieldsets-to-tabs; non-Tern TUI image protocols; a fallback typed
  reply in a worker pane after a non-ask question.
- **Fetch-only:** `http(s)` image reached the local server but no rendered
  image node was observed; do not present it as a confirmed visual path.
- **Not tested:** actual PNG capture of the live form (DOM/text only);
  confirmed `http(s)` rendering; a form with two top-level fieldsets;
  Kitty/sixel in a non-Tern TUI; ACP/RPC form rendering; a live-pane
  screenshot command; `--wait` on a worker question (it blocks the manager).
