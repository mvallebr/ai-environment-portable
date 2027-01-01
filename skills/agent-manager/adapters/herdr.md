# Adapter: herdr

Use when `hc` (herdr-core) is available and the manager runs in a herdr
terminal/space (no Tern `tern-delegate`). Workers are real terminals in
herdr-core; `herdr-kanban` provides the GitHub Projects/Issues board and
worktrees per ticket.

## Opening the manager

Start the herdr server/app if it is not running (`herdr`), then create one
workspace named `gestor` at the manager directory:

```sh
herdr workspace create --cwd ~/git/gestor --label gestor --focus
```

Run `omp` in that workspace's shell, or start it directly in a pane at an
interactive prompt:

```sh
herdr agent start gestor --kind omp --pane <pane-id>
```

Check with `herdr workspace list`; if `gestor` already exists, focus it
instead (`herdr workspace focus gestor`). Open the kanban board via the
`herdr-kanban` plugin action/board. One workspace serves all repositories; do
not create a workspace per repository.

## Prerequisites

- `hc` on PATH (`herdr-core`); an agent CLI installed and signed in (omp by
  default, or Codex/Claude/etc.).
- `herdr-kanban` plugin (`herdr plugin install jellespijker/herdr-kanban`),
  configured against a GitHub Project v2 if you want its board/claim flow;
  `gh auth refresh -s project` as needed. Otherwise use `gh` directly.
- The manager runs in a tab/space; `hc run` called from a terminal makes the
  worker a **child** of that terminal by default (notes about completion are
  typed into the parent unless `--no-notify` / config `notes = false`).

## Worker commands

```sh
# start the coder (non-blocking), named and labelled for the task
hc run --bg --name <proj>-<issue>-coder --cwd "<worktree>" \
  --label "task=<proj>#<issue>" --label "role=coder" omp
hc send <proj>-<issue>-coder "<task brief>" --wait

# create the reviewer ONLY when the first actual review is due, not at task
# start and not as an idle standby. Seed it with templates/reviewer-brief.md
# plus the review packet/diff/ACs:
hc run --bg --name <proj>-<issue>-reviewer --cwd "<worktree>" \
  --label "task=<proj>#<issue>" --label "role=reviewer" omp
hc send <proj>-<issue>-reviewer "<reviewer brief + packet/diff>" --wait

# inspect / control
hc ls                      # live terminals
hc ls --all                # finished too
hc get <terminal>          # details
hc read <terminal>         # screen and history
hc wait <terminal>         # wait until it stops working
hc wait --children         # wait for helpers
hc interrupt <terminal>    # stop key
hc kill <terminal>         # end program
hc label <terminal> task=<proj>#<issue> role=reviewer
```

- **Lazy reviewer creation.** Start only the coder at task creation. Create the
  reviewer after the coder reports review-ready work/commit or when a Design
  Grill design review is due, using `templates/reviewer-brief.md` plus the
  applicable packet/diff and issue/ACs; do not run an empty standby turn. Once
  created, keep the same reviewer and use `hc send` follow-ups by name. Add the
  reviewer row to the sessions comment only when created. Choose the reviewer
  harness/model from `references/reviewers.md`; the `omp` launch above is the
  generic command when OMP is the selected reviewer harness.
- `hc send --wait` waits for the turn that send started; `--if idle|working`
  guards delivery; `--timeout` bounds the wait.
- Replace a harness/model: cannot change a live terminal's program; kill or
  leave the old worker and `hc run --bg --name <proj>-<issue>-reviewer-2 ...`
  with a different command, seeding the handoff summary as its first `hc send`.
  If the reviewer was never created, there is no old worker to replace: use the
  selected policy route when creating the first reviewer at the review need.
- `--on <machine>` runs the worker on another machine; `--outlive-parent` keeps
  it alive if the parent ends; `--cwd` sets the worktree.

## Parallel orchestration in herdr

`hc run --bg` starts a worker without occupying the manager. A child worker's
completion notes are typed into the parent by default (only `--no-notify` or
`notes = false` suppresses them), so the manager's event source is the same:
act on the completion for that worker and issue, never wait for unrelated
workers before doing so. Use `hc send <worker> "<task>"` without `--wait` when
several issues are live; `--wait` occupies the manager for that one turn.

If notes are disabled or a note was missed, `hc wait --children any --json`
(from the manager's herdr terminal, optionally with a timeout) is the fallback
event source: it returns on the next turn end, blocked, error or exit of *any*
child, not on one specific worker, so the manager can process that issue and
loop. `hc wait <terminal>` is the narrower form for the single turn you cannot
proceed past. `hc events --children-of <parent> --json` streams the same facts
when a long-lived watcher is preferable.

- `hc ls --json` gives each worker's `state` and `turn` counter; treat a
  worker whose `turn` advanced past your processed value as news to read with
  `hc read <terminal>`. There is no turn id string; the per-issue record needs
  the worker name/label plus the last processed `turn`.
- Reconcile after a missed event, app restart, or `--no-notify` child with
  `hc ls --all` + `hc read <terminal>`; a finished worker whose result you have
  not processed is an incident, not silence to ignore.
- Never poll single workers with sleeps: completion notes are the primary
  event source, and each returned note is acted on before anything unrelated;
  `hc wait --children any` is the loop fallback.
- Record per-issue state and the finalization gate from the manager skill;
  unpushed finished work still triggers a one-issue owner decision request in
  the same turn the issue reaches its landing decision, and the manager executes
  the approved push/PR/merge/close.

### Periodic worker check

Herdr has **no verified periodic plugin/timer trigger** in this setup, so do
not claim one. Completion notes and `hc wait --children any --json` remain the
primary event source. Reconcile after every completion, owner return or
suspicious silence, and before any long idle period:

```sh
hc ls --json
hc ls --all --json       # finished terminals too
hc read <terminal>       # the changed worker, read-only
```

Classify and record exactly as in the Tern periodic check: a blocked/asking
worker is a worker question (record worker/pane/topic, point the owner in one
line, never copy/answer/relay); a finished turn beyond the per-issue processed
counter is unprocessed work to read and process now; healthy working workers
are left alone. Use `hc get` for metadata and `hc read` only when the live
state/result is needed. Never use `hc send`, interrupt, kill or any pane write
during the check.

Safe fallback: run the inventory manually at least every 30 minutes while the
workspace is active, or configure an **external** timer (for example a
user-level systemd timer) whose action is a read-only inventory and a
notification to the owner. A timer that sends a prompt into the manager's
terminal would itself be a supported-path dependency; verify it on this
machine before relying on it, and never make it send to, answer or mutate a
worker. This limitation is documented rather than simulated with an assumed
Herdr API.

### Worker questions in their own terminal

herdr has no OMP `ask` form. A worker asking a routine clarification or decision
must state the explicit typed fallback before writing a short question in its
own terminal pane; the question itself must carry the current context, 2-4
options and consequences, and then end the turn. The owner focuses that worker
terminal and types the answer there; the worker continues on its next turn. The
manager records worker/pane, may point the owner to the terminal in one line,
and keeps other loops moving; it must not copy, answer or relay the question.
Plan/scope/acceptance changes and push/PR/merge/close remain manager-owned owner
decisions. Before using "owner-gated", check whether a worker, `human_infra` or
`human_cdk` can do the dependency (DNS/work there, key generation,
`mcp-publisher publish`, GH metadata and app/API verification are delegate work).
Reserve it for identity documents/biometrics, MFA/login the owner must perform,
and manager-owned push/PR/merge/close/publish approval. If a harness in this
path has its own verified question UI, use that; otherwise the typed text
question is the fallback. Completion notes still reach the manager, after the
turn.

### Owner decision presentation

herdr has no OMP `ask`-form path. Use the compact text package in
`templates/owner-decision.md` (tables and short evidence; no assumption that
images, SVG, Mermaid or collapsible details render). State the explicit typed
fallback before asking; a status line, chat note, issue comment or "pending
owner-gated" item is not a request. The package itself must carry the concise
decision context (problem, current state/facts, why now, options and
tradeoffs); a brief chat preamble is optional/secondary and not a substitute.
Run the owner-decision pre-ask checklist (and the helper's `--check` when using
a spec) before asking; missing required fields or missing in-package context
block the ask. Before using "owner-gated", check
whether a worker, `human_infra` or `human_cdk` can do the dependency; DNS/work
there, key generation, `mcp-publisher publish`, GH metadata and app/API
verification are delegate work. Reserve it for identity documents/biometrics,
MFA/login the owner must perform, and manager-owned push/PR/merge/close/publish
approval. Ask a genuine owner step immediately; keep the in-package context
concise and the full package in the issue comment. For a visual change, the
compact package must still carry post-change screenshots as test evidence
(before/after where feasible, relevant viewports/themes/states) via paths/links
in the issue; do not replace them with prose and do not claim they render in
herdr. If there is no runnable surface, state that limitation explicitly. The
one-issue, complete-evidence and manager-executes rules are unchanged.

A landing/merge decision carries the PR URL in the package's `PR` evidence line
(`#<n> https://<host>/<repo>/pull/<n>`), so the owner can inspect the PR before
answering. Push the branch and open the PR unmerged first, under an earlier
push+PR authorization for that exact commit or through that early authorization
asked alone first; the landing decision is then a separate request for the same
issue. If no PR can exist yet, write `not opened yet — <reason>` with the
concrete blocker; never a bare "no PR" or `TBD`.

### Dedicated OS/setup worker: `os-cfg`

All OS-configuration, harness-configuration and setup-repository work uses the
persistent worker named `os-cfg` in `~/ai-environment-portable` (or its issue
worktree):

```sh
hc run --bg --name os-cfg --cwd "$HOME/ai-environment-portable" omp
hc send os-cfg "<brief>"            # its child notes/events reach the manager

# follow-up: same worker/session (--wait only when no project loop is live)
hc send os-cfg "<follow-up>"
```

Do not create `<project>-<issue>-coder`/`-reviewer` workers for OS or
setup-repository work. Use the working coder model policy from
`references/reviewers.md`; if the worker's harness/model must change, follow
the replacement rule above with a handoff.

## Board and worktrees

- `herdr-kanban` board (plugin action/board in herdr-app or TUI, configured in
  `.herdr-kanban.toml`): GitHub Projects v2 + Issues columns Triage / Ready /
  In Progress / Review / Done; claiming a ticket creates an ephemeral worktree
  and opens a herdr tab for the agent. `herdr-kanban done <issue>` rebases,
  runs checks, pushes/opens review, moves the card and closes the issue; run it
  only after the owner has approved that exact landing action for the issue,
  and the manager executes it then.
- Without herdr-kanban, the manager creates worktrees with
  `git worktree add ... -b task/<issue>-<slug>` and uses `gh` for issue
  comments/labels/PRs.
- One manager space for all repos; use `hc label` and worker names to group by
  project/task.

## History

- `hc read <terminal>` prints the terminal screen and history while the
  terminal/core keeps it; `hc ls --all` lists finished terminals.
- Closing the herdr window/app does not close herdr-core terminals; `hc kill`
  or `hc rm` (or closing via the app) ends/removes them.
- Harness transcripts remain in each harness's store (omp:
  `~/.omp/agent/sessions/…`; `omp --resume <id|path>`; Codex: its own session
  store / `codex resume`). Record session refs and resume commands in the
  issue's `<!-- agent-manager:sessions -->` comment and the local ledger
  `~/.local/state/agent-manager/ledger.jsonl`; do not rely on a closed app tab.
