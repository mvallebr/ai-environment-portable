# Adapter: Tern

Use when `tern-delegate` is installed and `$TERN_PANE` is set (the manager is
an omp chat inside a Tern session; the session daemon owns the workers).

## Opening the manager

```sh
tern new session gestor --cwd ~/git/gestor -- omp
```

If the `gestor` session already exists: `tern ls`, then
`tern focus gestor/<block>` (or open the session from the session switcher).
Open the board with the palette (`Ctrl+Shift+P`) → **Open Git Tasks**. One
session serves all repositories; do not create a session per repository.

## Prerequisites

- `tern` and `tern-delegate` on PATH (the plugin provides palette/Live Panel;
  the CLI is linked by the plugin installer, usually `~/.local/bin/tern-delegate`).
- `tern-delegate roles --json` shows the roles available (defaults `omp`,
  `codex`; add `coder`/`reviewer`/ACP roles in `~/.config/tern-delegate/config.toml`
  — see `examples/tern-delegate.toml`). `omp` must be discoverable on the Tern
  host PATH: link `~/.local/bin/omp` to `~/.local/share/tern/omp/bin/omp`
  (`terminal-plugins.sh --apply` in the repository does this).
- Trusted OMP files `~/.omp/agent/config.yml` and `models.yml` must not be
  group/world-writable (`harden-omp-agent.sh` in the repository; bootstrap runs it).
  Keep a working `modelRoles.default`, and pass `--model` explicitly on a
  worker's first dispatch as shown below; follow-ups by worker name inherit it.
- The local tern-delegate patch set (`extras/tern-delegate/patches/`, applied
  by `scripts/terminal-plugins.sh --apply` through
  `scripts/tern-delegate-patch.sh`) lets the OMP driver accept OMP built-in
  model routes (`openai-codex/...`, `opencode-go/...`) in `--model` so every
  policy reviewer in `references/reviewers.md` can run as a worker, and makes
  live follow-ups and concurrent waits safe across Tern plugin reloads. Re-run
  `scripts/tern-delegate-patch.sh --apply` after updating the plugin; the
  script stages/tests the patches outside the watched plugin folder, writes one
  short batch (one reload), and waits for the bridge to settle. Patch `0003`
  reports a silently downgraded `--notify-parent` and adds live out-of-order,
  busy-parent and reload-spanning completion tests; see
  `ai-environment-portable/docs/tern-delegate-patches.md` for the inventory
  and known limitations.
- Git Tasks pane (optional) lists issues/PRs of selected repositories and
  creates worktrees/agent tabs; the manager drives workers through
  `tern-delegate` so worker names and history stay predictable.

## Worker commands

Create/continue a worker (same `--name` on later turns keeps its session and
history):

```sh
# coder, harness omp — working default route
tern-delegate send coder "<task brief>" --name <proj>-<issue>-coder \
  --title "<proj>#<issue> · coder" --cwd "<worktree>" \
  --model minimax/DeepSeek-Flash:max --notify-parent

# reviewer — do NOT send this at task start. Create it only when the first
# actual review is due; first prompt = templates/reviewer-brief.md + the
# review packet/diff/ACs (not a standby checklist). Pass the policy-reviewed
# model route (table in references/reviewers.md; default luna-reviewer).
tern-delegate send reviewer "<reviewer brief + review packet/diff>" \
  --name <proj>-<issue>-reviewer --title "<proj>#<issue> · reviewer" \
  --cwd "<worktree>" --readonly --model openai-codex/gpt-6-luna --notify-parent
# other policy reviewers use their route instead, e.g.
#   astra-reviewer -> --model openai-codex/gpt-6.3-astra
#   muse-reviewer  -> --model opencode-go/muse-ember-1.1
#   deepseek-minimax-reviewer -> --model minimax/DeepSeek-Flash:max

# follow-up in the same worker session: target the worker name only
tern-delegate send <proj>-<issue>-coder "Apply review findings: ..." --notify-parent
# reviewer follow-up only after the reviewer was created
tern-delegate send <proj>-<issue>-reviewer "Re-review commit abc..." --notify-parent
```

- **Follow-ups inherit the stored launch configuration.** A send whose target is
  an existing worker name inherits its role, scope, cwd, model, effort,
  readonly, no-subagents, preset, placement, title, and pane; do not repeat
  `--role/--cwd/--model/--readonly/--effort/--preset`. Repeating a conflicting
  value is allowed; a conflicting explicit `--cwd`, `--model`, or
  `--readonly/--no-readonly` fails with an actionable error telling you to omit
  the flag or stop and recreate the worker. To use a different **launch**
  model/harness or workspace, stop the worker and start a replacement (same
  name after stop or `<name>-2`) with `templates/handoff-summary.md`. If the
  reviewer has not been created yet, there is no reviewer to stop or hand off:
  use the selected policy route when creating the first reviewer at the review
  need. A temporary active-model switch in an OMP tab is not a launch change
  (see **Quota/429 recovery** below).

- **Reviewer creation is lazy.** Create only the coder at task start. Create
  the reviewer after the coder reports review-ready work/commit or when a
  Design Grill design review is due, not as an idle standby. Seed it with
  `templates/reviewer-brief.md` + the applicable packet/diff and issue/AC
  context; do not send an empty standby/checklist turn. Once created, keep the
  same reviewer across rounds and use follow-ups by name. The reviewer row in
  the issue sessions comment is added only when created.
- **Concurrent plugin reloads do not break in-flight waits.** Tern watches the
  plugins folder and reloads every plugin when any file there changes (changes
  batched over 300ms); running workers keep their panes and are restored. The
  patched CLI retries `wait`/`ls`/`read`/`ping` across a transient unload for up
  to ~15s, waits for worker restore before commands, and a `send --wait` that
  was interrupted after dispatch resumes waiting for the already-running turn
  (it does not resend the prompt). A plain send interrupted after dispatch fails
  with an explicit "in flight" message telling you to check `tern-delegate ls`
  and `wait` before resending. Apply plugin/config changes only through
  `scripts/tern-delegate-patch.sh --apply` (never hand-edit plugin files during
  a review loop) and verify with `tern-delegate ls` afterward; do not stop
  workers because of a plugin reload.

- `--return-on-waiting` (only with `--wait` and without `--notify-parent`)
  returns early when the worker enters `waiting_input`. For a routine worker
  question, do not answer it from the manager: point the owner to the worker
  tab and continue. `tern-delegate answer` is a technical fallback, not the
  normal path for worker questions.
- Busy worker: `--on-busy queue` or `--on-busy interrupt`.
- Retry/failure: `tern-delegate read <name>` then `tern-delegate retry <name>`
  for a non-quota fault. For quota/429, ask the owner first; see **Quota/429
  recovery** below.
- Inspect/control: `ls`, `read <name>`, `show <name>` (right split),
  `show <name> --tab`, `hide <name>`, `panel toggle`.
- Replace a worker (persistent harness/model change): launch settings
  (including model) are frozen at creation. `--fresh` only replaces an idle
  worker with the same launch configuration; to change the launch
  model/harness, `stop` the old worker and start a replacement with the same
  name and explicit `--model` (or a new name like `...-reviewer-2`) carrying
  the handoff brief. A live worker's launch config cannot be changed in place;
  its OMP active model can be switched temporarily in its own tab for an
  owner-authorized quota/429 recovery (below).
- Close: `tern-delegate stop <name>` ends the worker and its tab.
- The route defaults in `~/.config/tern-delegate/config.toml` (`coder` and
  `reviewer` → `minimax/DeepSeek-Flash:max`) remain for manual dispatch; the
  reviewer policy is applied per review via `--model`, never by a hard-coded
  role default.

### Quota/429 recovery in Tern

When a worker completion/`read` shows provider quota/429, preserve the live
worker and ask the owner **one question for that worker** before any
`stop`/`--fresh`/handoff/new prompt. Offer the two options exactly:

- **A — Recreate with handoff:** stop/recreate with
  `templates/handoff-summary.md`; the new session continues from the handoff;
  the live tab/session is lost. The manager executes.
- **B — Keep the same worker/session and switch the OMP model in its own tab,
  then retry:** no handoff, no new worker, no launch-config change; the
  same context is preserved. The owner switches; the manager retries.

For B, the supported path is:

1. `tern-delegate ls --json` and `tern-delegate read <name>`; note the worker
   name, `pane`, observed `model`, stored `model_override`, state, and the
   quota/429 text. `tern-delegate show <name> --tab` focuses the worker tab;
   the owner can also click its child tab (or use `tern focus <pane>` from a
   Tern pane).
2. In the worker's OMP composer, use the **session-only** model switch:
   - `Alt+M` opens OMP's session-only model selector (the default OMP keybind
     `app.model.select`); or
   - type `/model` and choose **Select model (temporary)** in the model picker.
   Choose a model that is not exhausted. Do **not** choose **Select model (set
   roles)**: the tern-delegate OMP overlay sets `modelRoleStorage: global`, so
   that option persists role/model changes beyond this worker/session.
   `Ctrl+P` cycles the session's enabled models (the OMP `--models` scope);
   tern-delegate does not pass `--models`, so this is OMP's enabled set, not a
   tern-delegate allowlist. The `/model` temporary choice is the deterministic
   path.
3. The worker and OMP session stay alive. `tern-delegate ls --json` may show
   the observed active label in `model` while `model_override` still names the
   frozen launch route; do not treat an unchanged `model_override` as proof the
   switch failed. Ask the owner to confirm the model shown in the tab.
4. After the owner confirms, run
   `tern-delegate retry <name> --notify-parent` (not `send`, not a new
   `--model`). The retry operation finds OMP's `omp.error` / `F5 to retry`
   surface and clicks Retry in the **same warm-worker pane and session**; the
   turn is retried with the active model and the context is preserved. Process
   the completion for the same worker/issue; no handoff row.
5. If retry reports no retryable fault, repeats the quota/429, or the owner
   cannot/does not switch, stop and ask again with the same two options; use A
   if chosen. Do not send a duplicate prompt, spawn a second worker, or use
   `--fresh` as a substitute for the owner's choice.

The switch is temporary/session-only; a later stop/recreate still uses the
frozen launch route. Record the owner's choice, active model before/after and
retry turn in the sessions comment/ledger and per-issue state.

No tern-delegate patch is needed for this path: `retry` already exists in the
installed CLI (it targets the faulted warm worker), and the OMP driver passes
no `--models`. Do not add a resume-with-new-model command; if a future
tern-delegate version loses the same-pane retry or the session-only picker,
re-evaluate under `scripts/tern-delegate-patch.sh` before changing the plugin.

Workers not on OMP (Codex/Pi/ACP) have no verified in-place model switch; offer
A only. If the owner chooses A for any worker, use the normal handoff and
replacement procedure.

## Periodic worker check

The portable setup links the read-only `agent-manager-check` Tern plugin from
`extras/agent-manager-check`; it is the real periodic trigger for this skill:

```sh
# from the setup repository; links the tracked package (no copy)
./scripts/terminal-plugins.sh --apply
tern plugin list --json          # agent-manager-check should be ready
```

The plugin is loaded in every Tern window and acts only where an agent's cwd
matches the manager workspace. It defaults to `$HOME/git/gestor` and can be
overridden with `AGENT_MANAGER_CWD`; set `AGENT_MANAGER_PANE` when more than
one agent shares that workspace. `AGENT_MANAGER_CHECK_INTERVAL_MS` exists for
local testing; the default is 1800000 (30 minutes), with a 5-second floor. Do
not lower it in normal use.

- It runs an immediate read-only sweep about 1.5 seconds after plugin load or
  reload/Tern restart, then every 30 minutes. It also schedules a debounced
  hint on actionable `agent_state` changes.
- It asks **only the manager's main OMP agent** (`cx.agents:try_ask`), never a
  worker, `os-cfg` or an unrelated agent, and only while that agent is `idle`.
  If the manager is `waiting_input` (an open owner form) or working, it defers;
  pending conditions are consolidated into one reminder at the next idle
  event/timer. It never interrupts or queues over a working turn.
- It asks only for **new actionable conditions**, using dedupe state in the
  plugin's Tern KV. Unchanged waiting/parked/working state is not asked again
  every half hour. A turn/state/manager identity change is a new condition;
  resolved conditions are pruned. On reload/restart the timer is re-armed and
  the sweep re-checks against persisted dedupe.
- The helper is `extras/agent-manager-check/check.py` (linked package path
  when used by the plugin). It runs `tern-delegate ls --json` and `tern agents
  --json --all-windows`, combines native `waiting_input`/`idle`/`working`/
  `exited` state with delegate `turn_id`, `queue_len`, `parked`, `readonly`
  and stale state, and reports only names/states — never question text or
  transcripts. It is read-only in every mode.
- Run it by hand for validation or when the plugin is unavailable:
  ```sh
  python3 "$HOME/ai-environment-portable/extras/agent-manager-check/check.py" \
    --json --dry-run --manager-cwd "$HOME/git/gestor"
  ```
  The palette command **Check workers now** runs the same helper without
  asking the manager. Pass `--processed-turn WORKER=TURN` (repeatable) for
  every turn already in that issue's `processed_turns`; an idle turn outside
  that set is unprocessed completion.
- If a plugin was installed as a copy rather than linked, the helper is at
  `"$(tern plugin dir)/agent-manager-check/check.py"`. If the manager window
  has no manager agent, the plugin skips; manual checking is the fallback.
  The plugin's 30-minute timer is Tern-specific; do not claim a scheduler in
  another harness.

Limits: the plugin is a manager reminder, not authorization to act on a
worker. The manager must re-query live state, record `worker_questions`,
point the owner to the worker tab in one line, process unprocessed turns, and
never answer, focus, interrupt, retry or stop a worker during the check. The
manager must remain in the Tern window where it can receive the prompt; a
window with no manager agent does not get one.

## Ask forms in the manager pane

The manager's **main OMP session** presents manager-owned owner-decision forms
(push/PR/merge/close, plan/scope/acceptance, setup-issue permission). Every
genuine owner request goes through `ask`; a status line, chat question or
"pending owner-gated" item is not a request. The form must be self-contained:
put the concise decision context (problem, current state/facts, why now,
options and tradeoffs) inside the form; a brief chat preamble is optional/
secondary and not a substitute. The helper renders the required `chat_context`
as the form's `Contexto` block. Worker clarifications belong in the worker
pane below, not here; their context must be inside their form.

Before using "owner-gated", apply the delegability check: the manager, a
worker, `human_infra` or `human_cdk` can do DNS/work in those repositories, key
generation, `mcp-publisher publish`, GH metadata and app/API verification.
Reserve owner-gated for identity documents/biometrics, MFA/login the owner
must perform, and manager-owned push/PR/merge/close/publish approval. If a real
owner step exists, ask now through `ask`; if `ask` is unavailable, state the
explicit typed fallback.

- Build the compact form with `templates/owner-decision-ask.html` or
  `scripts/owner-decision-preview.py`; use the radio form for the manager-owned
  action. Run the helper's `--check` on the spec before generating `form.html`;
  missing branch/HEAD/commits/diff/checks/review/findings/risks/decisions/issue
  link/consequence fields, or missing visual evidence when required, block the
  ask. Do not use `<fieldset>` for a simple decision or `<details>` as a hiding
  device. Do not use a booldeck in a manager owner-decision: findings,
  implementation/UX choices and Design Grill choices are worker questions in
  the worker's pane (`worker-question.md`). Keep the in-form context concise;
  never paste the full text package before the form. See the shared
  self-contained-form rule.
- A landing/merge decision carries the PR URL: push the branch and open the PR
  (unmerged) before the form, under an earlier push+PR authorization for that
  exact commit or through that early authorization asked alone first; the
  helper's `PR` evidence row renders above the choices. Only when no PR can
  exist yet does it read `not opened yet — <reason>`; `--check` rejects a
  missing or URL-less PR row.
- For a visual change, the manager form and issue evidence must include actual
  post-change screenshots as test evidence (block-level local images, before/
  after where feasible, relevant viewports/themes/states). The composite
  preview or Design Grill mockups do not replace implemented-change screenshots.
  Verified Tern supports local PNG/SVG/file images outside labels/tables; fill
  `visual_evidence` in the helper or the form's visual-evidence block.
- Verified in Tern 1.0.7 / omp 19.9.0: radio + `+ Add note` + `Other…`,
  tables, block-level `<img>` (PNG/SVG/file/data), inline SVG, Mermaid, and
  booldeck cards with images/Mermaid. The booldeck applies to the worker
  question path, not a manager owner-decision. Images inside labels or table
  cells become `alt` text; `<details>` does not collapse. Full evidence stays
  in the issue comment; use a composite SVG/Mermaid/table when a visual is
  needed.
- The form renders in the pane's `tv-dock`. `tern capture <block> --surfaces`
  may show text but is not proof of images or controls. For a live test form:
  `tern focus <block>`, then `tern ctl tree`/`tern ctl dump`; close the test
  block with `tern close <block>`.
- Paths: the manager runs at `~/git/gestor`; put previews under
  `decision-previews/<issue>/`. Relative paths and absolute `file://` URLs
  were verified; `data:` SVGs too. Keep images outside labels/table cells and
  under 10 MiB. Tern's native surface (`sf-image`/`sf-img-svg`) draws them; no
  Kitty/sixel setup is needed for this path.
- Full verified matrix, limits and reproduction commands:
  `ai-environment-portable/docs/tern-ask-rendering.md`.

## Worker questions in the worker pane

Routine clarification and decision questions belong to the **worker's own tab**;
the manager must not copy, ask or answer them. `ask` is a built-in OMP tool:

- **Unrestricted OMP worker** (no `--readonly`/`--no-subagents`): the driver
  adds no `--tools`; OMP's default tools include `ask`. Verified live: real
  worker, form in its child tab, owner B + Submit, worker received
  `{"path":"b"}`.
- **Restricted worker**: patch `0004-omp-worker-ask.patch` adds `ask`:
  `--readonly` gets `read,grep,glob,ask`; `--no-subagents` gets
  `read,edit,write,bash,grep,glob,ask`. Verified live in both modes.
- **Frozen launch**: a worker started before 0004 keeps its old tool list. A
  pre-0004 `--readonly`/`--no-subagents` worker has no ask until stopped and
  recreated with a handoff. The earlier `ask-render-test` was a real
  `tern-delegate` worker restricted this way, not a subagent.
- **Owner answer**: focus the worker's child tab (Rail, `tern-delegate show
  <name>`, or `tern focus <pane>`) and submit/cancel in the native form; use
  `+ Add note` per option. The worker receives the form data in the same turn
  and resumes. `--notify-parent` delivers the completion after the turn; the
  manager gets no notification when the form opens. Do not use `--wait` for a
  worker that may ask; it blocks the manager.
- **Form contents**: the worker's ask form must carry the question, current
  context/state, options and consequences inside the form; a preceding chat/
  completion line or a status note is not enough. Ask immediately when the
  owner step is known; do not leave it as "pending owner-gated".
- **Manager's role**: a waiting worker is recorded as a worker question, not an
  owner-decision request. This includes accepting/fixing a review finding
  within the accepted brief (including Minor or Important), implementation/UX/
  wording tradeoffs and Design Grill choices; they are asked here, never in a
  manager owner-decision form. The manager may point the owner to the tab in
  one line and keep other loops moving; it must not paste the question/options
  or answer it. Plan/scope/acceptance and push/PR/merge/close stay manager-owned.
- **Fallback**: if ask is unavailable (subagent, other harness, or form render
  failure), the worker states the typed fallback explicitly, writes a clear
  question in its pane with context/state/options/consequences, and ends the
  turn; the owner focuses the worker and types the answer there; the worker
  continues on the next turn. Manager relay is the last resort and only when
  the worker pane cannot be reached.
- The worker question template is `templates/worker-question.md`; start from
  `worker-question-ask.html` for a radio question, or reuse
  `worker-question-deck.html` for independent yes/no triage. Keep the
  question and context inside the form, options with consequences, notes;
  visuals only when verified. If the worker or an infra worker can do the
  dependency, do it instead of asking the owner.
- Verify a live worker form: dispatch the worker with `--notify-parent` (not
  `--wait`), `tern focus <pane>`, `tern ctl tree`/`dump`; the form is in the
  worker's `tv-dock`. `tern capture --surfaces` is not the form. Full worker
  evidence and reproduction: `ai-environment-portable/docs/tern-worker-questions.md`.

### Design Grill artifacts

For a Design Grill, the coder owns
`~/.local/state/agent-manager/research/<issue>/` (`design-spec.md` plus
`mockups/`); use `templates/design-grill-brief.md`. It must make no tracked
edits/commits. Mockups are static HTML/CSS or SVG; Playwright screenshots cover
light/dark at 320/390/1440 with an overflow check. Ask forms in its tab embed
local block-level `<img>` PNG/SVG (verified limits: not inside labels/table
cells), and the owner answers there. The design reviewer uses
`templates/design-review.md`; the manager posts the reviewed spec and starts
implementation only after the owner's decision. The full mockup recipe and
protocol are in the design-grill brief.

## Parallel orchestration in Tern

`--notify-parent` is the normal mode when several issues are live. It returns
immediately; when the manager pane is idle, Tern injects a message of the form

```text
[tern-delegate] Worker `<name>` finished (result=done, scope=personal, elapsed=..., turn_id=<id>).
Full output: <path>

Preview:
<up to 900 chars>
```

Each completion names its worker and turn id, so it maps to one issue. If the
manager is busy, completions queue and arrive as one message
(`[tern-delegate] N workers finished while the main session was busy:`) with a
`---` section and its own worker header per completion; process every section
separately, in delivery order. Use `--wait` only for a single blocking turn
that nothing else can proceed past — a plain `send --wait` occupies the manager
while other workers finish.

Per-worker, non-blocking primitives:

- `tern-delegate ls --json` — each row has `state` (`working`, `idle`,
  `waiting_input`, `exited`, `legacy`), `turn_id`, `model`, `queue_len`,
  `readonly`, `placement`. An idle worker whose `turn_id` is missing from or
  not recorded in the issue's processed set is finished work you have not
  handled.
- `tern-delegate wait <name> --turn-id <turn>` — waits only for that worker's
  turn (or the current one when `--turn-id` is omitted). Completed-turn history
  survives the worker's next turns but not a plugin reload; `wait` across a
  reload is retried by the patched CLI.
- `tern-delegate read <name>` / `read <name> --turn-id <turn>` — the result;
  use the no-turn-id form after a reload or when the turn history was lost.
- `tern-delegate answer ... <name>` — resolve a worker question immediately so
  that issue can continue.

After a reload or restart, reconcile before dispatching anything new: list the
workers, compare every idle `turn_id` with the processed set, read and act on
those you missed. See the manager skill's **Parallel orchestration** section for
the per-issue state and finalization gate, and its **Owner decisions** section
for how a finished issue is put to the owner.

## Known limitations (local patches 0001–0004)

These are properties of the current local patch set, not upstream
tern-delegate guarantees. Full inventory and verification commands:
`ai-environment-portable/docs/tern-delegate-patches.md`.

- **Tern-wide reload.** Tern watches the whole plugins folder and reloads
  *every* plugin when any file there changes (changes batched over ~300ms).
  The patched CLI retries `wait`/`ls`/`read`/`ping` for up to ~15s and waits
  for worker restore, but an already-running older CLI (started before the
  reload) can still fail once; rerun the command. Do not hand-edit plugin files
  during a review loop; use `scripts/tern-delegate-patch.sh --apply`.
- **Failed restore marks workers legacy.** Workers with a stored fingerprint
  are re-verified on the next load; a legacy worker without a fingerprint must
  be stopped and recreated (`tern-delegate stop <name>`, then a new dispatch
  with the handoff brief).
- **Plain send is not auto-resent.** A `send --notify-parent` accepted by the
  bridge and interrupted by a reload is not retried or resent; check
  `tern-delegate ls`, `wait`/`read` before sending again. Only
  `send --wait` resumes waiting by turn id.
- **Retry window ~15s.** A longer reload must be retried manually; the CLI then
  reports that the plugin did not finish reloading.
- **Local, not upstreamed.** Updating or reinstalling tern-delegate drops the
  patches; re-run `scripts/tern-delegate-patch.sh --apply`. `bootstrap.ps1`
  (Windows) does not apply them. Only the OMP driver is extended; Codex, Pi and
  ACP behavior is unchanged.
- **0004 is launch-time only.** An already-running worker keeps the tool list it
  was launched with; a pre-0004 read-only/no-subagent worker cannot use `ask`
  until stopped and recreated with a handoff. The patch adds ask to new
  restricted workers; unrestricted workers already had OMP defaults.
- **Cold route lookup.** When `--model` is absent from `models.yml`, the OMP
  driver spawns `omp models --json` once, bounded to 5s. That may create OMP's
  `models.db` cache; if the lookup fails, it falls back to `models.yml`.
- **Delivery waits for an idle manager.** Completions are injected only when
  the manager pane is idle (not while working, and not while it waits for tool
  input); otherwise they queue and arrive as the batch described above. That is
  a queue, not an interrupt: treat a batch as one turn with several results.
- **One-tick notice window.** A completion notice is queued one tick after the
  turn settles. A plugin reload in that same tick can drop it because
  completed-turn history is not persisted; the result is still recoverable from
  the worker pane with `ls --json` and `read <name>`. Reconcile after every
  reload instead of assuming silence means nothing finished.
- **Pending queue cap.** A manager pane holds at most 16 pending completion
  notices; beyond that a completion degrades to a `Worker finished · <name>`
  toast. Recover those workers with `ls` + `read`.
- **Silent notification downgrade.** If the notification target is
  unavailable/unauthorized (main pane gone, different session or scope, send
  issued outside the manager pane), the plugin still dispatches but without
  notifying. Patch `0003` makes the CLI print
  `Warning: worker '<name>' will NOT notify the parent pane`; treat it as a
  failed async dispatch, not a success. Queued (`--on-busy queue`) and
  interrupted sends have no turn yet and no warning; they keep the target
  resolved at queue time.
- **Failed delivery fallback.** If the parent session closed or changed while a
  notice waited, the notice degrades to a toast; the result never becomes an
  agent message. `ls`/`read` remain the recovery path.

### Dedicated OS/setup worker: `os-cfg`

All OS-configuration, harness-configuration and setup-repository work uses the
persistent worker named `os-cfg` in `~/ai-environment-portable` (or its issue
worktree):

```sh
tern-delegate send omp "<brief>" --name os-cfg \
  --cwd "$HOME/ai-environment-portable" \
  --model minimax/DeepSeek-Flash:max --notify-parent

# follow-up: same worker/session (use --wait only when no project loop is live)
tern-delegate send os-cfg "<follow-up>" --notify-parent
```

Do not create `<project>-<issue>-coder`/`-reviewer` workers for OS or
setup-repository work. Use the explicit working coder model recipe from
`references/reviewers.md`; if the worker's model/harness must change, stop it
and replace it with a handoff (`os-cfg-2`) per the replacement rules above.

## Worktrees and board

- Git Tasks pane (`Open Git Tasks` in the palette, or `,` settings): multi-repo
  issues/PRs; `w` on an issue creates a worktree and starts an agent tab; `p`
  runs PR review. Settings store repositories and clone folders (e.g. `~/git`).
- The manager may create worktrees itself (`git worktree add
  ~/git/<repo>-worktrees/<issue>-<slug> -b task/<issue>-<slug>`) and pass
  `--cwd` to `tern-delegate send`.
- Tern sessions: one manager session (e.g. `gestor`) with the omp manager block
  and the Git Tasks block on the right (`tern new session gestor --cwd ~/git/gestor
  -- omp`; open Git Tasks via palette). Workers open as child tabs under the
  manager.

## History

- Manager/worker transcripts are harness-owned: omp writes
  `~/.omp/agent/sessions/<cwd-key>/<timestamp>_<uuid>.jsonl`; resume with
  `omp --resume <id|path>` (or `omp -c`) in the worker's worktree cwd.
- While a worker lives: `tern-delegate read <name>` (last assistant message or
  pane lines) and the Tern scrollback/screen via the daemon.
- `stop` or closing the tab ends the program; `tern-delegate` no longer knows
  the worker, but the harness session file remains resumable. Closing the Tern
  window/quitting the app does not close daemon panes; closing a block/tab/
  session does; daemon restart/upgrade keeps programs running; reboot restores
  panes through Tern's reopen (`--restore`/`--resume` for omp).
- Write session refs and resume commands into the issue's
  `<!-- agent-manager:sessions -->` comment on start, each handoff and close;
  keep the local ledger at `~/.local/state/agent-manager/ledger.jsonl`.
