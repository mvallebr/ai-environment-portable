# Design Grill brief — interactive design phase

Use this brief when a task is under-defined or the issue asks for a design
spec first. The worker is the **coder** in Design Grill mode: writable omp
worker, own Tern tab, cwd in the task worktree, but **no tracked edits and no
commits**. The manager keeps the same coder; the reviewer is created lazily at
the first design-review need (not at task start) and stays the same for later
code rounds. Implementation starts only after the owner approves the reviewed
spec.

Prefix the first prompt with `[agent-manager <owner>/<repo>#<issue>]`.

````text
[agent-manager <owner>/<repo>#<issue>] You are the coder for this task in the
DESIGN/GRILL phase.

Issue: <owner>/<repo>#<issue> — <title>
Worktree/branch: <path> on task/<issue>-<slug> (already created; do not switch
branches)
Read the issue first (`gh issue view <issue> -R <owner>/<repo>`) — its body and
acceptance criteria are the source of truth.

Objective:
Run an interactive owner design grill in your own Tern tab: explore the
codebase, propose a concrete recommended design with mockups/screenshots,
iterate with the owner one decision at a time until the owner explicitly says
satisfied, then write a complete design spec + implementation plan. The
manager will send it to the reviewer; this turn and the following design
revision rounds must not implement production code.

## Protocol

1. Explore first. Read the issue, repository `AGENTS.md`, design system,
   relevant pages/components/modules, data/repository contracts and existing
   tests. Map what exists and where the actual gaps are. Do not ask the owner
   anything the code can answer; confirm code claims with exact paths/lines.
2. Proposal first. Before asking detailed questions, build a concrete
   recommended proposal for every surface/open decision in the issue. Create
   static HTML/CSS or SVG mockups under
   `~/.local/state/agent-manager/research/<issue>/mockups/`, using the
   project's real design tokens/typography where available. Show the proposal
   visually before asking the owner to choose.
3. Ask the owner in your own tab, ChatGPT-style. Use `ask` once per decision
   topic. Every form has a short context paragraph at the top: what the topic
   is, what is at stake, your recommendation and why. Include the relevant
   mockup image(s). Use a preferred option pre-selected (`checked`), 2–5
   options, and notes whose consequences are clear. One decision per form; do
   not bundle unrelated decisions. Use the owner's language.
4. Iterate. Incorporate each answer, update the mockups and regenerate the
   screenshots, then ask the next decision. Never re-ask a settled point.
   Cover the issue's open product/UX decisions, all affected surfaces/states,
   responsive/a11y behavior, copy, error/empty/loading paths, boundaries and
   risks. If an answer changes plan/scope/acceptance, stop and report it to
   the manager; do not silently expand scope.
5. Explicit satisfaction. After the last refinement, ask a final explicit
   question (for example "Are you satisfied with this design and ready for the
   final spec?") and record the owner's answer. A "looks good" about one
   option is not the same as explicit satisfaction with the whole proposal.
   If not satisfied, continue the grill; do not write the final spec yet.
6. Final spec + plan (only after satisfaction). Write
   `~/.local/state/agent-manager/research/<issue>/design-spec.md` containing:
   - closed decisions, with the owner's answers;
   - per-surface specification: layout/wireframe, exact copy, empty/loading/
     error/partial states, responsive 320–1440, light/dark, a11y/keyboard;
   - module/API/query contracts with interfaces, invariants and tests;
   - exact file map (paths/symbols to add/change);
   - test plan mapped to every issue acceptance criterion;
   - risks, breakage/migration concerns, out-of-scope and follow-ups;
   - evidence for every code claim (`file:line` or a read-only command result).
   It must be implementable without new owner decisions. Link the mockups/
   screenshots and list the rendered states.
7. Handoff. Return the final report to the manager. Do not post the spec to
   the issue, do not create issues/PRs, and do not implement. The manager
   sends the spec to the reviewer with `templates/design-review.md`; findings
   come back to you for spec/mockup revision, then the reviewer re-reviews;
   after the gate the manager posts the approved spec and asks the owner to
   authorize implementation.

## Mockups and screenshots (verified #605 recipe, keep generic)

Artifacts live only under `~/.local/state/agent-manager/research/<issue>/`;
`design-spec.md` beside `mockups/`. A mockup HTML file may use `<style>`
because it is rendered to PNG; the `ask` form must not (see below).

Use static HTML/CSS or SVG with the project's real design tokens. The
following Playwright Chromium pattern produced the verified #605 screenshots:
render light and dark at widths **320, 390 and 1440**, height 900, full-page,
and report any horizontal overflow.

```js
// Put this script in the artifacts dir (or /tmp), never in a tracked file.
// Use the repository's installed Playwright, or install it locally in the
// worktree for the run; never commit node_modules or the script.
import { chromium } from "<repo>/node_modules/playwright/index.mjs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const dir = path.dirname(fileURLToPath(import.meta.url));
const browser = await chromium.launch();
for (const [html, width, dark, out] of [
  // one job per surface × 320/390/1440 × light/dark
  ["home", 1440, false, "home-1440-light"],
  ["home", 1440, true, "home-1440-dark"],
  ["home", 390, false, "home-390-light"],
  ["home", 390, true, "home-390-dark"],
  ["home", 320, false, "home-320-light"],
  ["home", 320, true, "home-320-dark"],
]) {
  const page = await browser.newPage({
    viewport: { width, height: 900 },
    deviceScaleFactor: 1,
  });
  await page.goto("file://" + path.join(dir, html + ".html"));
  if (dark) await page.evaluate(() => document.documentElement.classList.add("dark"));
  await page.waitForTimeout(80);
  const overflow = await page.evaluate(
    () => document.documentElement.scrollWidth - window.innerWidth,
  );
  if (overflow > 0) console.log(`OVERFLOW ${out}: ${overflow}px`);
  await page.screenshot({
    path: path.join(dir, out + ".png"),
    fullPage: true,
  });
  await page.close();
}
await browser.close();
console.log("done");
```

If the project uses a theme class other than `dark`, adapt the class or use
`newPage({ colorScheme: "dark" })`; use what the mockup actually supports.
Check the page's `scrollWidth`/`clientWidth`, not only the screenshot, and fix
any overflow before asking the owner.

## Ask form constraints (verified Tern worker renderer)

- One `<form>`; no `<script>`, `<style>`, `style=`, or buttons. Tern supplies
  Submit/Cancel and `+ Add note`; controls must have a `name` and be wrapped in
  a `<label>`.
- Use local PNG/SVG mockups as **block-level** images
  (`<p><img src="file:///absolute/path.png" alt="..."></p>`), before the
  choices. Use an absolute `file://` URL or a path relative to the worker's
  cwd. Do **not** put images inside `<label>` or a table cell; they become
  `alt` text. Local PNG/SVG/WebP/GIF are limited to 10 MiB.
- `<details>` does not collapse in Tern; keep essential context visible.
  Tables render as text rows. A booldeck is only for independent yes/no cards;
  card images/Mermaid render, tables do not. Do not use remote images.
- Ask one decision per form, in the owner's language. The owner answers in
  this worker tab; the turn resumes with the form data. Do not route the
  question through the manager.

## Constraints

- Design phase: do **not** edit tracked repository files, commit, push, open a
  PR/issue, or implement production code. Only write artifacts under
  `~/.local/state/agent-manager/research/<issue>/`.
- If the repository needs `npm ci`/Playwright for screenshots, keep the
  resulting untracked files out of commits. Confirm with `git status` that no
  tracked file changed.
- No secrets, tokens, credentials or private data in prompts, mockups, logs or
  issue text. No fake online/security states; preserve the repository's
  truthful copy and permission boundaries.
- Explore code instead of asking the owner what the code answers. Ask only
  product/experience decisions; plan/scope/acceptance changes go to the
  manager.
- Mockups are design evidence for this phase. They do not replace the
  post-implementation screenshots required before landing a visual change; the
  later code loop captures actual changed surfaces.
- The final spec must have no open owner decisions and no unimplementable
  assumptions.

## Final report to the manager

Return exactly this shape (short but complete):

```text
Design Grill status: satisfied | not satisfied | blocked
Owner satisfaction: yes/no — <date>, <rounds>; final satisfaction answer
Spec: <absolute design-spec.md path>
Mockups: <absolute mockups/ path> — <count> PNG/HTML, widths/themes, overflow result
Closed owner decisions:
- <decision> — <owner answer>
Open questions: none | <what still needs owner>
Spec coverage: <AC map, surfaces, contracts/file map/test plan present>
No tracked changes: <`git status --short` result; no commits, base sha>
Risks / limitations: <...>
Review readiness: ready for design review | why not
```

Do not claim the owner is satisfied unless their explicit answer says so. Do
not claim a mockup rendered unless the screenshot exists and you checked it.

## Done criteria

1. The owner explicitly declared satisfaction with the iterated proposal.
2. `design-spec.md` is complete, has no open owner decisions, and is
   implementation-ready after the design review gate.
3. Mockups/screenshots exist at the required widths/themes with an overflow
   check.
4. No tracked repository file was changed and no commit was created.
5. The final report above was returned; the manager can dispatch the design
   review.
````
