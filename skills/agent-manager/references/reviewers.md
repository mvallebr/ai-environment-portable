# Reviewers, harnesses and handoff

`review-loop/reviewer-policy.yaml` (from the `review-loop` skill beside this
one, or `skills/review-loop/reviewer-policy.yaml` in
`ai-environment-portable`) is the **single source** for:

- the default reviewer (`defaults.reviewer`);
- availability fallback order (`fallback_on_rate_limit`);
- opt-in reviewers (`opt_in`);
- loop defaults (`min_loops`, `max_loops`, `quality_gate`).

Never hard-code a different order here. Read the policy file when selecting a
reviewer or falling back.

## Default harness

The manager's workers default to **omp** for both coder and reviewer. The
reviewer policy's aliases are omp reviewer definitions shipped by
`ai-environment-portable` (`extras/omp-agents/`). When a worker uses omp with
a policy alias, select the same model the alias uses (or run the alias through
omp's agent support) and keep the role's `--readonly` for the reviewer.

| Policy alias | Default harness | Model (when the alias is run in omp) |
| --- | --- | --- |
| `luna-reviewer` | omp | `openai-codex/gpt-6-luna` |
| `muse-reviewer` | omp | `opencode-go/muse-ember-1.1` |
| `deepseek-minimax-reviewer` | omp | `minimax/DeepSeek-Flash:max` |
| `deepseek-reviewer` | omp | `opencode-go/deepseek-v4.1-flash:max` |
| `deepseek-opendesign-reviewer` | omp | `open-design/deepseek-v4.1-flash-eco:max` |
| `kimi-reviewer` | omp | `open-design/kimi-k3.2-flash-eco:high` |
| `minimax-reviewer` | omp | `minimax/MiniMax-M3.1-Flash:max` |
| `minimax-m4-reviewer` (opt-in) | omp | see `optional/omp/minimax-m4-reviewer.md` |
| `astra-reviewer` (opt-in) | omp | `openai-codex/gpt-6.3-astra` |

The table above mirrors the model lines in `extras/omp-agents/`; if they
differ, the agent file and the policy win. A worker role in
`~/.config/tern-delegate/config.toml` may instead pin a fallback model; for a
review, pass the selected reviewer's route from the table with `--model` when
dispatching. `--effort <level>` (or a `:effort` suffix on `--model`) mirrors
the alias `thinkingLevel` when desired.

### Decision: Tern-delegate model catalog route (updated 2026-12-30)

`tern-delegate`'s OMP driver (`drivers/omp.py`) validates `--model` against
the routes under `providers` in `~/.omp/agent/models.yml` and — with the local
patch set under `extras/tern-delegate/patches/` (`0001` adds OMP's own resolved
catalog via `omp models --json`; `0002` adds reload-safe CLI retry, follow-up
inheritance and observed-model tolerance) — also against OMP's built-in
providers such as `openai-codex` and `opencode-go`. `scripts/tern-delegate-patch.sh`
applies the set for `scripts/terminal-plugins.sh`/bootstrap: it stages and
tests the patches outside the watched Tern plugin folder, installs the changed
files in one batch (one plugin reload), and waits for the bridge to settle.
Re-run it after a tern-delegate plugin update. The OMP catalog lookup only runs
when the requested route is not already declared in `models.yml`, and the
existing executable trust checks and scope guards still apply (`Launch.routes`
still contains only configured routes plus the role/override routes). Without
the patch, `tern-delegate` rejects built-in routes before launch even though
`omp` itself can run them.

**Decision:** do not duplicate the built-in providers in `models.yml` (their
auth and endpoints are owned by OMP's built-in catalog; duplicating them risks
route conflicts). Keep the `coder` and `reviewer` role defaults at
`minimax/DeepSeek-Flash:max` for manual dispatch, and select any reviewer named
in `reviewer-policy.yaml` by passing its table route via `--model`:

```sh
tern-delegate send reviewer "<brief>" --name <project>-<issue>-reviewer \
  --cwd "<worktree>" --readonly --model <policy model route> --notify-parent
```

`reviewer-policy.yaml` remains unchanged and authoritative: Luna
(`openai-codex/gpt-6-luna`) is the default, and opt-in/fallback reviewers use
their own routes (for example `openai-codex/gpt-6.3-astra` for
`astra-reviewer`, `minimax/DeepSeek-Flash:max` for
`deepseek-minimax-reviewer`). If a worker refuses a policy route, run
`scripts/tern-delegate-patch.sh --apply` and report the error; the route must
not silently fall back to another reviewer.

## Worker dispatch recipe (Tern / tern-delegate)

Always pass `--model` explicitly when dispatching a worker, including the
first turn. `tern-delegate` freezes the resolved omp model roles in an
immutable launch overlay; changing `~/.omp/agent/config.yml` later does not
change an existing warm worker, so never rely on the inherited
`modelRoles.default` for a task.

Use the configured role `coder` for the coder and `reviewer` for the reviewer
(the `omp` role remains available for manual/general workers) unless the user
explicitly asked for another configured role/harness (e.g. `codex`):

```sh
# coder — first working route in the tern-delegate OMP catalog
tern-delegate send coder "<task brief>" \
  --name <project>-<issue>-coder --title "<project>#<issue> · coder" \
  --cwd "<worktree>" --model minimax/DeepSeek-Flash:max --notify-parent

# reviewer — create only when the first review is actually due (after the
# coder reports review-ready work/commit or a design review is due), not at
# task start. First prompt = templates/reviewer-brief.md + review packet/diff;
# no standby checklist turn. Pass the policy-selected route from the table.
tern-delegate send reviewer "<reviewer brief + review packet/diff>" \
  --name <project>-<issue>-reviewer --title "<project>#<issue> · reviewer" \
  --cwd "<worktree>" --readonly --model openai-codex/gpt-6-luna --notify-parent

# opt-in and fallback policy reviewers use their own route, for example:
#   astra-reviewer             -> --model openai-codex/gpt-6.3-astra
#   muse-reviewer              -> --model opencode-go/muse-ember-1.1
#   deepseek-minimax-reviewer  -> --model minimax/DeepSeek-Flash:max
#   deepseek-reviewer          -> --model opencode-go/deepseek-v4.1-flash:max
```

For follow-up rounds target the existing worker name only
(`tern-delegate send <project>-<issue>-reviewer "Re-review commit abc..."
--notify-parent`; use `--wait` only when no other worker is live):
the CLI inherits the stored role, scope, cwd, model, effort, readonly, preset
and pane, so do not repeat `--role/--cwd/--model/--readonly`; a conflicting
explicit flag is rejected with an actionable error instead of changing the
worker. A live worker's observed model may be an OMP display label containing
a private-use glyph; the patched plugin treats an empty/unprintable observed
model as unobserved and authorizes against the stored/launch route, so do not
restart a worker for that error. If the model/route is dead, the policy falls
back, or the user requests a model/harness change:

- stop the old worker (`tern-delegate stop <name>`) and start a replacement
  with the same name and explicit `--model` (the launch fingerprint includes
  the model, so `--fresh` alone cannot switch it), or use `<name>-2`;
- seed the replacement with `templates/handoff-summary.md`.

### One reviewer per issue and parallel dispatch

- Keep **one coder** and **at most one reviewer** per issue. The coder starts at
  task creation; the reviewer is created at the first review need, never as an
  idle standby. Once created, keep exactly one; never spawn a second parallel
  reviewer for the same issue. Replacing the reviewer is a stop + handoff +
  replacement, never two reviewers working the same diff. If the reviewer has
  not been created yet, the first creation uses the selected policy route with
  `templates/reviewer-brief.md` + the packet; there is no old worker to stop.
- **Send the review as soon as the commit lands.** If the reviewer does not
  exist yet, create it now with the packet; do not wait for unrelated workers
  (for example an `os-cfg` plugin/config patch, another task's coder, or
  another repository's review) before dispatching the review; the distinct
  workers run concurrently.
- A Tern plugin/config reload does not end workers: panes survive and are
  restored while the CLI retries transient unloads (waits resume; `send --wait`
  resumes an already-running turn). Apply plugin changes only through
  `scripts/tern-delegate-patch.sh --apply`, verify with `tern-delegate ls`
  afterward, and do not stop or duplicate workers because of a reload.
- **Per-issue review state.** Record the reviewer dispatch turn id, the coder
  head/commit under review, the round, the score and the policy gate. Mark the
  turn processed when the packet arrives; never track review state only in your
  head across a reload or a long queue.
- **Act on the packet immediately.** Below gate: send the findings to the same
  coder worker in the same turn. At/above gate and checks passing: this issue
  has reached its landing decision — ask the owner about that issue alone with
  `templates/owner-decision.md` (evidence, exact action, consequences) and
  prepare the close report; don't wait for another issue's review. While the
  manager was busy, several packets can arrive batched; rate each issue
  separately.
- **Never hold a finished coder.** A coder that reports done is either sent to
  its reviewer (checks pass) or answered for that issue. Record finished local
  commits in that issue's state and report its status; do not push or ask the
  landing decision before the gate. Early push is its own decision, asked alone
  and only when the issue cannot progress without it.
- **One owner decision at a time.** If a request is unanswered and another
  issue reaches its decision point, queue it and name only the queued issue
  ids; ask the oldest next. Never send a numbered approvals list or a single
  yes/no covering several issues.
- Do not push, merge or close on your own initiative; those are owner decisions
  in this workflow, requested per issue with the commit/PR evidence. After
  approval the manager and workers execute them and report the result.

Prerequisites fixed by the portable setup: `omp` must be visible on the Tern
host's PATH (link `~/.local/bin/omp -> ~/.local/share/tern/omp/bin/omp`;
`scripts/terminal-plugins.sh --apply` does this) and OMP's trusted config
files under `~/.omp/agent` must not be group/world-writable (the
repository's harden-omp-agent.sh script). Keep `~/.omp/agent/config.yml`
`modelRoles.default` on a working route; the coder recipe still passes
`--model` explicitly.

## User-requested harness

The user may ask for a different harness for the coder or the reviewer (for
example "review with Codex"). Honor that request only when a matching role is
configured (e.g. `codex`, or an ACP role for Claude/other agents). The
reviewer policy still governs **which reviewer** is chosen and what happens
when it is unavailable: a policy fallback, or quota exhaustion after the owner
chooses handoff, may force a different model or harness. An owner-authorized
temporary in-tab model switch is a session recovery, not a policy change.

### Quota/429 before switching

Quota exhaustion/429 is not automatically a handoff. Before stopping or
recreating any worker, ask the owner one question for that worker with two
options:

- **A — Recreate with handoff:** apply the handoff/replacement procedure below.
  The new session continues from the handoff; the live session/context is lost.
- **B — Keep the same worker/session and switch the OMP active model
  temporarily in its tab, then retry:** no handoff, no new worker, no launch
  route change; the same context continues. The owner switches; the manager
  runs the retry after the owner confirms. Exact Tern commands and picker
  choices are in `adapters/tern.md`. The switch must be the session-only /
  temporary path, never a persistent role/model change.

The reviewer policy fallback applies only when the owner chooses A, or after
B's retry still fails/gets quota; it is not applied before the owner's choice.
If the adapter has no verified in-place switch for the harness, B is
unavailable; offer A only. Do not retry the exhausted route or hand off before
the owner answers.

## Switching reviewer while keeping context

A live worker's launch harness/model cannot be changed in place. On policy
fallback, a requested launch harness/model change, or a quota/429 after the
owner chooses A (or B's retry fails):

1. Detect the trigger from the worker result/error (rate limit, quota,
   unavailable model, explicit user request). For quota/429, follow
   **Quota/429 before switching** first; do not stop/handoff until the owner
   chooses A or B's retry fails.
2. If a reviewer exists, ask it for a concise final packet (score, findings,
   open questions, verdict) if it has not already delivered one.
3. If a reviewer exists, write `templates/handoff-summary.md` in the manager:
   task + acceptance criteria, branch/worktree and current commit/diff, prior
   findings and decisions, rounds already done, what the new reviewer must
   verify, and the policy reason for the switch. If it was never created, skip
   this handoff.
4. If a reviewer exists, replace it: stop the old one and create
   `<project>-<issue>-reviewer-2` with the new harness role/model and the
   handoff as its first prompt, or use `--fresh` on the same name when idle
   and the adapter supports it. If it was never created yet, do not stop or
   hand off; create the first reviewer with the selected route and
   `templates/reviewer-brief.md` + the current packet when review is due.
   Keep the coder worker whenever possible.
5. Update the issue's `<!-- agent-manager:sessions -->` comment and the local
   ledger: add the reviewer row when it is first created, or the handoff row
   (old worker/harness → new worker/harness, reason, session refs) when an
   existing reviewer was replaced. Do not create a standby row before then.

The same handoff procedure applies when the coder changes harness/model: keep
the branch/worktree, carry the task brief and current diff, and continue the
review loop with the same reviewer if it is still suitable.
