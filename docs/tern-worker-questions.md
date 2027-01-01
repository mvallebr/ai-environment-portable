# Direct worker questions in Tern — verified flow and limits

This is the Tern-specific evidence for the manager rule that workers ask the
owner in their own tab. The visual form capabilities are in
`docs/tern-ask-rendering.md`; the manager steering is in
`skills/agent-manager/SKILL.md`, `templates/worker-question.md` and
`adapters/tern.md`.

Verified on 2026-12-30 against **Tern 1.0.7 (e66a2e0)** and **omp 19.9.0**.

## Why the previous test failed, and why it was not proof

The driver (`py/drivers/omp.py`) adds a restrictive `--tools` list only when
the worker is launched with `--readonly` or `--no-subagents`:

- `--readonly` → `read,grep,glob` before patch 0004;
- `--no-subagents` → `read,edit,write,bash,grep,glob` before patch 0004;
- neither flag → **no `--tools` flag**, so OMP's default tool set (including
  `ask`) applies.

`ask-render-test` was a **real `tern-delegate` worker**, not a subagent
(`tern-delegate ls` and `tern process` showed its pane and launch command).
It had been launched with `--readonly`/`--no-subagents`, so its tool list had no
ask. Its blocked completion was the restricted launch, not a renderer
limitation. An unrestricted real worker has ask.

Patch `0004-omp-worker-ask.patch` adds `ask` to both restricted lists:
`read,grep,glob,ask` for read-only and
`read,edit,write,bash,grep,glob,ask` for no-subagents. The patch's
`tests/test_drivers.py` asserts both lists and that the unrestricted command
has no `--tools`.

## Live matrix

| Worker launch | Tool evidence | Result |
| --- | --- | --- |
| Real worker, no `--readonly`/`--no-subagents` | `tern process` argv: `omp --profile default --config …` (no `--tools`) | `ask` form opened in the worker child tab; owner clicked **B + Submit**; worker received `{"path":"b"}` and resumed in the same turn. |
| Real worker, `--readonly` after 0004 | `--tools read,grep,glob,ask --no-extensions --no-skills --no-lsp` | Form opened; owner clicked **B + Submit**; worker received `{"path":"b"}` and resumed. |
| Real worker, `--no-subagents` after 0004 | `--tools read,edit,write,bash,grep,glob,ask --no-extensions --no-skills` | Form opened in the worker pane; test stopped after observing it. |
| Pre-0004 `--readonly`/`--no-subagents` worker | `--tools` list without ask | Blocked; no form. Historical evidence, fixed by 0004 for new workers. |

The form is the same Tern native form described in
`docs/tern-ask-rendering.md`: radio/`+ Add note`, tables, local images,
inline SVG, Mermaid, boolean deck; images in labels/table cells are `alt`;
`<details>` is flattened. It opens in the worker's `tv-dock`, not in the
manager chat. The form must carry the question, current context/state, options
and consequences; a preceding chat line alone is not enough. If `ask` is
unavailable, state the typed fallback explicitly. The live worker tests used a
text/radio form; image/Mermaid in a worker pane was not repeated separately
(the renderer is the one verified in `docs/tern-ask-rendering.md`).

## Owner flow

1. The owner focuses the worker child tab (the Rail, `tern-delegate show
   <name>`, or `tern focus <pane>`).
2. The worker's form is in that pane; the owner selects an option, optionally
   uses `+ Add note`, and submits or cancels.
3. The `ask` tool returns the form data to the worker **in the same turn**; the
   worker resumes and can report the decision in its completion.
4. The manager gets the completion through the existing `--notify-parent`
   path after the worker turn. It gets **no** notification when the form opens;
   `tern-delegate ls` shows `waiting_input`, and the Tern Live Panel/rail shows a
   waiting worker. The manager may point the owner to the tab in one line but
   must not paste the question/options or answer it.

Do not use `--wait` on a worker that may ask: the send blocks the manager until
the owner answers. `--return-on-waiting` is only available with `--wait` and
without `--notify-parent`; it is a special single-turn path, not the routine
dispatch.

## Reproduce

Apply the patch (the script stages, tests, installs in one batch, and waits for
the Tern plugin reload):

```sh
cd ~/ai-environment-portable
scripts/tern-delegate-patch.sh --apply
```

Launch a real worker and a compact form:

```sh
mkdir -p /tmp/worker-ask-test
cat >/tmp/worker-ask-test/form.html <<'HTML'
<form>
  <h1>Qual caminho seguir para o teste?</h1>
  <p><strong>Contexto:</strong> pergunta rotineira; sem push/merge.</p>
  <p><label><input type="radio" name="path" value="a" checked> A — opção A</label></p>
  <p><label><input type="radio" name="path" value="b"> B — opção B</label></p>
  <p>Use + Add note para registrar uma observação.</p>
  <p>Sua resposta retoma este worker no mesmo turno.</p>
</form>
HTML

cd /tmp/worker-ask-test
tern-delegate send omp "Read /tmp/worker-ask-test/form.html and call ask exactly once with html set to its exact content. After it returns, reply with only the submitted JSON." \
  --name worker-ask-default --cwd /tmp/worker-ask-test \
  --model open-design/deepseek-v4.1-flash-eco:max --notify-parent

# test restricted variants:
#   --readonly --notify-parent
#   --no-subagents --notify-parent

tern-delegate ls                     # worker state: waiting_input
tern focus <pane>                    # the worker child tab
tern ctl tree | jq '.. | objects | select(has("text")) | .text'
tern ctl tree | jq '.. | objects | select(.tag? == "button") | {class,rect,text}'
# The owner clicks an option and Submit in the form.
tern-delegate read worker-ask-default
```

In the live test, clicking B then Submit returned `{"path":"b"}` to the
worker. The worker's answer is authoritative; the manager does not relay.

## Limits and fallback

- **Launch-time only.** A live worker keeps its launch tool list. A worker
  started before 0004 with `--readonly`/`--no-subagents` cannot ask until it is
  stopped and recreated with the handoff. Unrestricted workers already had ask.
- **Plugin reload can mark workers legacy.** Applying 0004 reloads every Tern
  plugin. In the live test, two existing reviewer workers were marked `legacy`
  at inspection; the manager should reconcile and stop/recreate them with the
  handoff. Coder workers continued. New workers get the patched lists.
- **No mid-turn manager signal.** `ask` is inside the worker turn; the manager
  learns of the wait through `ls`/Live Panel, not a completion. Do not relay.
- **Manager-owned decisions stay manager-owned.** Plan/scope/acceptance changes
  and push/PR/merge/close approvals do not go through the worker form; the
  worker stops and reports to the manager, which asks the owner through
  `templates/owner-decision.md`. The manager's self-contained form carries its
  decision context inside the form and is validated with the pre-ask
  checklist/`--check`; a brief chat preamble is optional/secondary. The worker
  form's in-form context does not replace that manager context.
- **Fallback text path.** If ask is unavailable (subagent, other harness, or a
  render failure), the worker writes a clear question in its own pane and ends
  the turn; the owner answers by typing in that pane, and the worker continues
  on the next turn. A manager relay is the last resort, only when the worker
  pane cannot be reached. The pre-0004 restricted worker is the concrete
  blocked example; the typed-reply path is the same OMP composer and was not
  separately exercised as a `tern-delegate` worker.
- **Other harnesses.** Codex/Pi/ACP workers do not have OMP `ask`; use the
  text/typed fallback and verify their own UI. herdr has no OMP ask path.

## Observed vs inferred vs not tested

- **Observed live:** unrestricted worker form; `--readonly` form after 0004;
  `--no-subagents` form after 0004; owner B+Submit; worker received
  `{"path":"b"}`; `waiting_input` state; `--notify-parent` dispatch accepted.
- **Historical:** a real pre-0004 restricted worker (`ask-render-test`) had no
  ask and blocked; not a subagent.
- **Inferred/steering:** manager does not relay; completion arrives after the
  turn; typed-reply fallback; plan/approval boundary.
- **Not tested:** a real worker after 0004 where ask is deliberately absent
  (all new Tern-delegate paths get it); image/Mermaid inside a worker form
  (same Tern renderer, verified in manager forms); `--wait` on a worker
  question; a manager-chat completion injection during a busy manager; non-Tern
  harness question UIs.

## Upstream changes

Patch 0004 is local, not upstreamed. Upstreaming would mean adding `ask` to
tern-delegate's restricted OMP tool lists. The no-relay manager behavior is
steering, not a plugin capability. No live-pane screenshot command or
collapsible `<details>` was added; the worker form uses the verified native
Tern form and the text fallback.
