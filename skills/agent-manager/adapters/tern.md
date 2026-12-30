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
  short batch (one reload), and waits for the bridge to settle.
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
  --model minimax/DeepSeek-Flash:max --wait

# reviewer, read-only, first turn is the standby checklist — pass the model
# route of the reviewer selected by review-loop/reviewer-policy.yaml
# (table in references/reviewers.md; policy default: luna-reviewer)
tern-delegate send reviewer "<reviewer standby brief>" --name <proj>-<issue>-reviewer \
  --title "<proj>#<issue> · reviewer" --cwd "<worktree>" --readonly \
  --model openai-codex/gpt-6-luna --wait
# other policy reviewers use their route instead, e.g.
#   astra-reviewer -> --model openai-codex/gpt-6.3-astra
#   muse-reviewer  -> --model opencode-go/muse-ember-1.1
#   deepseek-minimax-reviewer -> --model minimax/DeepSeek-Flash:max

# follow-up in the same worker session: target the worker name only
tern-delegate send <proj>-<issue>-coder "Apply review findings: ..." --wait
tern-delegate send <proj>-<issue>-reviewer "Re-review commit abc..." --wait
```

- **Follow-ups inherit the stored launch configuration.** A send whose target is
  an existing worker name inherits its role, scope, cwd, model, effort,
  readonly, no-subagents, preset, placement, title, and pane; do not repeat
  `--role/--cwd/--model/--readonly/--effort/--preset`. Repeating the same value
  is allowed; a conflicting explicit `--cwd`, `--model`, or
  `--readonly/--no-readonly` fails with an actionable error telling you to omit
  the flag or stop and recreate the worker. To use a different model/harness or
  workspace, stop the worker and start a replacement (same name after stop or
  `<name>-2`) with `templates/handoff-summary.md`.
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

- Synchronous for a review loop: `--wait`; asynchronous: `--notify-parent`
  (result returns to the manager pane when the turned turn finishes).
- `--return-on-waiting` returns early when the worker asks a question or needs
  approval; answer with `tern-delegate answer ... <name>` or focus its tab.
- Busy worker: `--on-busy queue` or `--on-busy interrupt`.
- Retry/failure: `tern-delegate read <name>` then `tern-delegate retry <name>`.
- Inspect/control: `ls`, `read <name>`, `show <name>` (right split),
  `show <name> --tab`, `hide <name>`, `panel toggle`.
- Replace a worker (harness/model change): launch settings (including model)
  are frozen at creation. `--fresh` only replaces an idle worker with the same
  launch configuration; to change the model/harness, `stop` the old worker and
  start a replacement with the same name and explicit `--model` (or a new name
  like `...-reviewer-2`) carrying the handoff brief. A live worker cannot be
  changed in place.
- Close: `tern-delegate stop <name>` ends the worker and its tab.
- The route defaults in `~/.config/tern-delegate/config.toml` (`coder` and
  `reviewer` → `minimax/DeepSeek-Flash:max`) remain for manual dispatch; the
  reviewer policy is applied per review via `--model`, never by a hard-coded
  role default.

### Dedicated OS/setup worker: `os-cfg`

All OS-configuration, harness-configuration and setup-repository work uses the
persistent worker named `os-cfg` in `~/ai-environment-portable` (or its issue
worktree):

```sh
tern-delegate send omp "<brief>" --name os-cfg \
  --cwd "$HOME/ai-environment-portable" \
  --model minimax/DeepSeek-Flash:max --wait

# follow-up: same worker/session
tern-delegate send os-cfg "<follow-up>" --wait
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
