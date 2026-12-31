# Periodic agent-manager worker check

The manager workspace has a real, portable periodic trigger: the Tern window
plugin `agent-manager-check`. It is linked from `extras/agent-manager-check`
through `terminal-plugins.yaml` and `scripts/terminal-plugins.sh`; the plugin
and its read-only Python helper stay in this repository. A documentation-only
reminder would not satisfy the workflow.

## What runs

- **Tern window plugin** `agent-manager-check`
  - arms an immediate timer on window/plugin load;
  - runs every 30 minutes while the Tern window is alive
    (`AGENT_MANAGER_CHECK_INTERVAL_MS`, default 1800000; 5-second floor for
    local tests only);
  - re-arms on plugin reload and Tern restart because the window entry runs
    again;
  - schedules a debounced check on actionable `agent_state` changes
    (`waiting_input`, `idle`, or leaving `waiting_input`);
  - asks only the manager's main agent, through `cx.agents:try_ask`; never a
    worker, `os-cfg` or an unrelated agent.
- **Read-only helper** `extras/agent-manager-check/check.py`
  - runs `tern-delegate ls --json` and `tern agents --json --all-windows`;
  - combines native Tern state with delegate state, turn id, queue, parked and
    readonly fields;
  - emits worker names/states and condition keys, never question text or
    transcripts.
- **Manager protocol** (`skills/agent-manager/SKILL.md` and the Tern adapter)
  - re-query live state, record `worker_questions`, point the owner to the
    worker tab in one line, process unprocessed idle turns, ignore healthy
    working workers, and never mutate a worker during the check.

## Classification

| Live observation | Manager action |
| --- | --- |
| Native Tern `waiting_input`, even when `tern-delegate ls` says `working`/`idle` | Worker question: record worker/pane/topic; point the owner to the tab in one line; never copy/answer/relay. |
| `idle` and turn id not in the issue's `processed_turns` | Read the result (adapter `read`), process it immediately, then mark the turn processed. |
| `working` and healthy | Leave completely alone; do not read, message, focus or interrupt. |
| `fault`, delivery error, `exited`, `legacy` | Record and handle per the skill; quota/429 still requires the owner's recovery choice. |
| `parked` | Inventory only. Surface only if `waiting_input` or an actionable stale condition; never unpark/message/focus. |
| Native state differs from `tern-delegate ls` | Native state wins; record the stale condition. |

`--processed-turn WORKER=TURN` lets the helper mark an already-processed idle
turn non-actionable. The plugin itself does not know the manager's processed
set, so it asks once per manager identity/worker/state/turn condition; the
manager still re-queries and ignores already-processed turns. The plugin's
dedupe state is its Tern `kv`, pruned when a condition resolves.

## Trigger lifecycle and delivery

- **Initial sweep:** ~1.5 seconds after the window entry loads (plugin load,
  reload, Tern restart). The seen set survives reload, so unchanged
  conditions are not repeated.
- **Every 30 minutes:** timer callback; if there are only unchanged
  conditions, it performs the read-only check without another manager prompt.
  This avoids repeated 30-minute owner/manager spam while still running the
  periodic trigger.
- **`agent_state` hint:** a debounced check for state changes that can need a
  manager, complementing the timer.
- **Manager busy:** the plugin asks only when the manager is `idle`; it does
  not interrupt a working turn. If the manager is itself `waiting_input` (an
  open owner form), it does not ask. New conditions remain pending and are
  consolidated into one reminder at the next idle `agent_state` or timer.
- **Dedupe:** condition identity includes manager identity, worker, pane,
  delegate/native state, turn id (or a hash of the last message identity when
  no turn id exists) and fault presence. Manager restart changes identity;
  turn/state changes create a new condition. No full message/question text is
  stored or sent.
- **No manager pane:** skip safely, re-arm, and expose the manual check. The
  manager window must be open in the Tern window where it can receive
  `try_ask`.

## Manual check

Palette command **Check workers now** runs the same helper without asking the
manager. From the manager workspace:

```sh
python3 "$HOME/ai-environment-portable/extras/agent-manager-check/check.py" \
  --json --dry-run --manager-cwd "$HOME/git/gestor"
```

For an installed copy instead of a linked package:

```sh
python3 "$(tern plugin dir)/agent-manager-check/check.py" --json --dry-run
```

Useful options:

- `--manager-pane PANE` — explicit manager agent; default is
  `AGENT_MANAGER_PANE`, then the agent whose cwd is the manager workspace.
- `--manager-cwd PATH` — default `AGENT_MANAGER_CWD` or
  `$HOME/git/gestor`.
- `--processed-turn WORKER=TURN` — repeatable; idle turns already processed.
- `--delegate-json FILE` / `--agents-json FILE` — deterministic fixtures.
- `--json` — machine-readable output for the manager; default human summary.

The helper is always read-only; `--dry-run` is explicit documentation of that
default, not a different mode.

## Install and live state

```sh
# preview; link the tracked local package, do not copy it
./scripts/terminal-plugins.sh
./scripts/terminal-plugins.sh --apply

tern plugin list --json          # expect agent-manager-check Ready
tern plugin reload agent-manager-check   # after changing the linked package
```

The setup links the plugin because it is a tracked local package. It has no
hard-coded home path. Overrides:

- `AGENT_MANAGER_CWD` — manager workspace (default `$HOME/git/gestor`).
- `AGENT_MANAGER_PANE` — explicit manager agent when more than one shares it.
- `AGENT_MANAGER_CHECK_INTERVAL_MS` — test only; default 30 minutes, minimum
  5 seconds.

The plugin's local KV keeps dedupe and the last check metadata under Tern's
plugin data; the repository and issue ledger do not store question text.

## Validation

Deterministic helper tests cover waiting native state versus stale delegate
state, idle processed/unprocessed turns, healthy working ignored, parked
waiting versus parked healthy, fault/delivery, exited, legacy, manager busy,
manager missing, condition identity changes, and that private question text
never enters output:

```sh
python3 -m unittest discover -s extras/agent-manager-check/tests -p 'test_*.py' -v
lua extras/agent-manager-check/tests/test_dedupe.lua
python3 -m py_compile extras/agent-manager-check/check.py
```

Tern plugin load, command registration and the initial timer/no-manager path:

```sh
tern plugin test extras/agent-manager-check --out /tmp/agent-manager-check-shots
```

Live read-only inventory with the current manager/workers:

```sh
python3 "$HOME/ai-environment-portable/extras/agent-manager-check/check.py" \
  --json --dry-run
git diff --check
./scripts/terminal-plugins.sh
```

The helper does not read questions, submit forms, focus panes or mutate
workers. The test scenarios intentionally use a headless Tern with no manager
and worker; they prove load/registration/timer safety, not live notification
delivery. A live plugin link and the platform's timer are verified separately
by checking `tern plugin list --json` and the plugin's last-check KV.

### Observed live (2026-12-31, Tern 1.0.8 / omp 19.9.1)

- `scripts/terminal-plugins.sh --apply` linked
  `agent-manager-check` from the tracked package; `tern plugin list --json`
  showed it **ready**, with no plugin problems.
- The initial timer fired about 1.5 s after the link and wrote
  `last_check` with `source: "timer"`, 9 workers and 6 actionable
  conditions. That early link run admitted a reminder while the manager was
  working, before the final idle-only admission rule; the final rule is
  covered by the Lua tests and defers while working. No worker was sent,
  answered, focused, retried or stopped.
- `tern plugin reload agent-manager-check` re-armed the timer: `last_check.at`
  advanced, `last_admission` stayed unchanged, and the persisted dedupe set
  prevented a repeat prompt. This is the reload/restart re-arm proof.
- Immediately after the final idle-only admission rule was applied, the
  manager was live in `waiting_input` (an open owner interaction). The next
  timer sweep recorded `last_check.manager_state: "waiting_input"` and
  `last_check.admitted: false`; `last_admission` stayed unchanged. The plugin
  did not interrupt or submit into the manager form.
- A manual live helper run at that point reported the manager as
  `working`, 9 workers and 6 actionable conditions with names/states only.
- A `tern-delegate` plugin reload temporarily left `turn_id: null` on
  delegate rows while Tern's native state remained authoritative. The helper
  used native state and the last-message identity fallback; this is exactly the
  stale `tern-delegate ls` case the manager must reconcile, not silently mark
  healthy.
- **Not observed:** a full 30-minute wall-clock interval (the timer code,
  initial sweep and reload re-arm were observed), a live manager **working**
  deferral turn (the Lua tests cover the idle-only gate; the live waiting-input
  form was deferred), and any Herdr scheduler (none is claimed). The headless
  Tern plugin test covers load, command registration, timer safety with no
  manager, and the no-manager command path.

## Herdr

Herdr has no verified plugin/timer API in this setup, so no scheduler is
claimed. Use completion notes/`hc wait --children any` as the primary source,
and run the manual `hc ls --json` / `hc ls --all --json` / `hc read` inventory
at least every 30 minutes while active or from a verified external timer that
only notifies the owner. Never let a timer send to, answer or mutate a worker.
See `skills/agent-manager/adapters/herdr.md`.

## Known limitations

- The periodic plugin is Tern-only; it needs the manager Tern window open and
  the linked package loaded. A closed window or a different harness gets no
  tick; use the manual helper/fallback.
- It inventories `tern-delegate` workers; arbitrary agents are not workers and
  are ignored. Native `waiting_input` is still honored for worker panes.
- The plugin's reminder is a tick, not evidence. The manager must re-query
  live state and must not trust stale names/states after admission.
- Dedupe is best-effort across concurrent windows/managers; it is scoped by
  manager identity and condition. Two manager panes with the same workspace
  should set `AGENT_MANAGER_PANE`.
- The plugin cannot know a manager's `processed_turns`; it may prompt once for
  an already-processed idle turn. The manager marks it processed and ignores
  it; pass `--processed-turn` to the manual helper for deterministic output.
- `tern-delegate ls` can be stale while a pending form exists; native Tern
  state wins when present.
