# tern-delegate local patch set — inventory, verification, limitations

The repository patches the installed `tern-delegate` Tern plugin locally so the
agent-manager workflow can run many policy reviewers and concurrent workers
safely. The patches are **not upstreamed** and are not part of the plugin's
release; they exist only where `scripts/tern-delegate-patch.sh --apply` ran.

## Inventory

| Patch | Files | What it fixes |
| --- | --- | --- |
| `0001-omp-native-model-catalog.patch` | `py/drivers/omp.py`, tests | The OMP driver validates `--model` against OMP's own resolved catalog (`omp models --json`) in addition to `models.yml`, so built-in routes (`openai-codex/...`, `opencode-go/...`) work for workers while configured routes avoid the extra lookup. Untrusted PATH-shadowed `omp` binaries are skipped. |
| `0002-concurrent-workers.patch` | `bin/tern-delegate`, `py/guards.py`, `window.luau`, tests | CLI retries `wait`/`ls`/`read`/`ping` across a Tern plugin unload (bounded ~15s), waits for worker restore, resumes `send --wait` by turn id after an unload, rejects a plain resent send with an in-flight error, and inherits the stored launch config on by-name follow-ups (conflicting `--cwd`/`--model`/`--readonly` are rejected). Tolerates empty/unprintable OMP display labels as an unobserved model. Exposes `restoring` in `ping`, retries a fingerprint-backed legacy restore on load, and keeps concurrent waits safe. |
| `0003-concurrent-notifications.patch` | `bin/tern-delegate`, `tests/test_cli.py`, `tests/tern_integration.py` | Reports a silently downgraded `--notify-parent` (`Warning: worker '<name>' will NOT notify the parent pane`) instead of letting the manager believe it will be notified. Adds live integration scenarios: two workers finishing out of order, both active across `plugins load`, and completions queued while the manager is busy. |
| `0004-omp-worker-ask.patch` | `py/drivers/omp.py`, `tests/test_drivers.py` | Adds `ask` to the restricted OMP tool lists: read-only workers get `read,grep,glob,ask`; `--no-subagents` workers get `read,edit,write,bash,grep,glob,ask`. Unrestricted workers already inherited OMP's default tools (including `ask`); this closes the two restricted paths. The tests assert the restricted lists and that the unrestricted command has no `--tools`. The worker's form opens in its own Tern pane; the owner answers there and the manager only receives the completion. |
| `0005-parent-draft-guard.patch` | `window.luau`, `tsp.luau`, `tests/tern_integration.py` | Delays parent completion, waiting and fault prompts while the parent's native chat composer has a non-empty draft. It reads the parent Tern surface's `dock` editor text and retries every 500ms until the draft clears, so a completion notice cannot overwrite a draft the owner is typing. Includes a deterministic `parent_draft` integration scenario. |

The patch script stages every unapplied patch in a temp copy **outside** the
watched plugins folder, strips runtime `__pycache__` from that copy before the
plugin tests, installs all changed files in one short batch (one Tern reload),
and waits for the bridge (`ping` without `"restoring": true`). Applied-state
markers in `scripts/tern-delegate-patch.sh` make it idempotent; add a marker
when adding a patch.

Apply or re-apply after any plugin update:

```sh
scripts/tern-delegate-patch.sh            # preview
scripts/tern-delegate-patch.sh --apply    # test + install + wait for reload
```

`scripts/terminal-plugins.sh --apply` and `bootstrap.sh` run the same command;
`bootstrap.ps1` (Windows) does not.

## Verification

Python unit tests (in the installed plugin or the staged copy; no Tern window
needed):

```sh
cd "$(tern plugin dir)/tern-delegate"
PYTHONDONTWRITEBYTECODE=1 python3 -B -m unittest discover -s tests -p 'test_*.py'
```

Live multi-worker scenarios (headless `tern plugin test` with the stub ACP
agents in `tests/tern_integration.py`; requires a Tern CLI):

```sh
cd "$(tern plugin dir)/tern-delegate"
python3 -B -c '
import tempfile, importlib.util
from pathlib import Path
spec = importlib.util.spec_from_file_location("ti", "tests/tern_integration.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
for t in (m.concurrent, m.concurrent_reload, m.concurrent_busy, m.parent_draft):
    with tempfile.TemporaryDirectory(prefix="td-", dir="/tmp") as d:
        t(Path(d), "en")
        print("OK", t.__name__)
'
```

What they assert:

- `concurrent` — beta finishes before alpha; the manager receives two separate
  completion messages, beta first, each with the worker name, turn id, result
  path and preview. Also asserts the main pane's transcript, not only the stub
  log.
- `concurrent_reload` — both workers are still running when `plugins load`
  reloads the package; both completions later reach the main pane with identity
  and order, so an in-flight turn is not lost across a reload.
- `concurrent_busy` — the manager is in a long turn while both workers finish;
  one batched message arrives afterwards with a separate section per worker,
  both names/previews, completion order preserved. This is the queue path, not
  an interrupt.
- `parent_draft` — a worker finishes while the parent composer holds
  `DRAFT-KEEP`; with 0005 the main receives `DRAFT-KEEP` before the completion
  notice, and no notice is injected while the draft exists. Without 0005 the
  completion notice arrives before the draft is submitted.

### Parent draft reset (0005)

The old `window.luau` called `cx.agents:ask(parent_pane, …)` from three
parent-facing paths whenever the parent agent was idle: completion notices,
worker waiting-input notices and fault notices. Tern's `cx.agents:ask` is a
`send` through the composer's normal submission path. The owner report
identified the reset on OMP while typing; that is consistent with this path.
The ACP stub used by the integration test preserves its draft, so the test
proves the notice is deferred until the draft clears, not that OMP itself
clears. A destructive live OMP reproduction was not run on the owner's working
manager because it would risk losing a real draft.

`tsp.composer_has_draft` reads the parent Tern surface (the `dock` composer
editor with `sendable: true`) and returns true for non-blank `p.text`. The
three paths call `defer_parent_prompt`; while a draft exists they leave the
prompt queued and poll every 500ms until it clears. The guard applies to
completion, waiting and fault prompts. It cannot inspect a parent whose native
surface is unavailable (remote/terminal or a surface that does not expose a
composer editor); the OMP upstream fix should preserve the draft in its
`send` handler. The local 0005 guard is the workaround for this setup.

The upstream `carly`/`layout`/`picker`/`scrolling` scenarios in the same file
are version-sensitive; on a newer Tern than the plugin's release they can fail
for unrelated UI assertions. Run the three concurrent scenarios plus
`parent_draft` when checking the patch set.

The 0004 unit assertions cover the restricted and unrestricted OMP tool lists;
the live worker test and its limits are in
[`tern-worker-questions.md`](tern-worker-questions.md).

## Known limitations and unresolved behavior

1. **Tern-wide reload on any plugins-folder change.** Tern watches the whole
   folder, not one plugin, and reloads every plugin (changes batched over
   ~300ms). The patched CLI retries `wait`/`ls`/`read`/`ping` for at most ~15s
   and waits for worker restore, but an **already-running older CLI** (one
   started before the patch/reload) can still fail once; rerun the command.
   Never edit plugin files by hand to change behavior; use the patch script.
2. **Failed restore can mark workers legacy.** A worker whose pane/parent/
   launch identity cannot be verified is marked `legacy` and refuses new turns.
   With a stored fingerprint it is re-verified on the next load (patch 0002);
   a legacy worker **without** a fingerprint must be stopped and recreated
   (`tern-delegate stop <name>`, then dispatch the handoff brief under the same
   or a new name).
3. **Plain send is not auto-resent.** A `send` (including `--notify-parent`)
   that the bridge accepted but a reload interrupted is not retried or resent;
   the CLI reports an in-flight error and tells you to check `ls`/`wait` first.
   Only `send --wait` resumes waiting by the already-dispatched turn id.
4. **Retry window ~15s.** A reload longer than that makes the CLI give up with
   an explicit message; rerun once the bridge answers.
5. **Patches are local and not upstreamed.** A tern-delegate update/reinstall
   drops them: re-run `scripts/tern-delegate-patch.sh --apply`. `bootstrap.ps1`
   (Windows) does not apply patches. Only the OMP driver is extended; Codex, Pi
   and ACP driver behavior is unchanged. Patch 0004 is **launch-time only**: a
   live worker keeps the tool list it started with, so a pre-0004 read-only or
   no-subagent worker needs stop + handoff + recreate to gain `ask`.
6. **Cold route lookup.** When `--model` is not in `models.yml`, the OMP driver
   spawns `omp models --json` once, bounded to 5s. That may create OMP's
   `models.db` cache; if the lookup fails it falls back to `models.yml` and the
   usual scope/trust checks still apply.
7. **Parent prompt delivery waits for an idle manager and blank draft.**
   Completion, waiting-input and fault prompts are injected into the manager
   pane only when it is idle (not while it runs a turn or waits for tool input)
   **and** the composer has no non-empty draft. While busy they queue; while a
   draft exists 0005 retries every 500ms and sends only after the draft clears.
   Treat a batch as a queue of results to process separately; it is not an
   interrupt. Draft detection needs the parent's Tern surface; a remote or
   terminal parent whose surface is unavailable falls back to the old behavior.
8. **One-tick notice window across a reload.** The completion notice is queued
   one tick after the turn settles, and completed-turn history is not persisted.
   A reload in that same tick can drop the notice. The result is recovered with
   `ls --json` (idle worker + `turn_id`) and `read <name>` (the no-turn-id form
   if history was lost). This is why the manager reconciles after every reload
   or suspicious silence.
9. **Pending queue cap.** One manager pane holds at most 16 pending completion
   notices. Beyond that a completion degrades to a `Worker finished · <name>`
   toast; recover it with `ls` + `read`.
10. **Silent notification downgrade.** If the notification target is
    unavailable/unauthorized (main pane gone, different session/scope, send
    issued outside the manager pane), the plugin still dispatches but without
    notifying. Patch 0003 prints
    `Warning: worker '<name>' will NOT notify the parent pane`; treat it as a
    failed async dispatch, not a success. For `--on-busy queue`/`interrupt`
    responses there is no turn yet and no warning; the queued item keeps the
    notification target resolved at queue time. If none was resolved, it runs
    without notifying — check `ls`/`read`.
11. **Failed delivery fallback.** If the parent session closed or changed while
    a notice waited, delivery degrades to a toast; the result never becomes an
    agent message. `ls`/`read` remain the recovery path.
12. **No per-worker event subscription.** The plugin has no "wait for any
    worker" or event-stream op. Per-worker waits are by name/turn id, and the
    manager's event source is the completion message. A manager that blocks on
    one worker cannot process another worker's completion until it yields; the
    workflow therefore requires asynchronous dispatch (`--notify-parent`) when
    several issues are live.

## Recovery matrix

| Symptom | Check | Action |
| --- | --- | --- |
| No completion message after a known finish/reload | `tern-delegate ls --json`; compare `turn_id` with processed set | `tern-delegate read <name>` (or `--turn-id`), mark processed, act |
| CLI: "did not finish reloading within 15s" | `tern-delegate ping --json` | rerun the command; if `restoring` stays true, inspect `tern plugin list` |
| CLI: "in flight" after send | `tern-delegate ls --json` for that worker | `wait <name> --turn-id <id>` / `read`; resend only if no turn started |
| Worker listed `legacy` | `tern-delegate read <name>` / pane state | with fingerprint, reload retries; otherwise `stop` and recreate with handoff |
| `will NOT notify the parent pane` warning | `tern-delegate ls`; notification target/session | do not rely on a notification; re-dispatch from the manager pane or use wait/read |
| Batched "N workers finished while the main session was busy" | each section's worker header/turn id | process each issue result separately in delivery order |
