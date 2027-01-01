# Worker question — before/after

Same routine question, answered in the worker's own Tern tab instead of being
retransmitted by the manager. Synthetic task; no push/merge happens.

## Before — worker ends, manager relays, manager relays the answer back

```text
[coder worker, final turn]
"Before I continue: which path should I use?
 A — keep the compatibility shim; B — remove it and update callers."

[manager chat]
Worker asks: which path?
<long context/evidence pasted here>
<ask form>
Owner: B
<manager sends "B" back to the worker>
```

Three hops: worker → manager → owner → manager → worker. The manager's chat
contains the worker's question, and the worker's turn is paused while the owner
reads it there.

## After — worker asks in its own pane; owner answers there

The worker calls `ask` with a compact form (start from
`templates/worker-question-ask.html`):

```html
<form>
  <h1>Qual caminho seguir?</h1>
  <p><strong>Contexto:</strong> os callers ainda usam o shim; a mudança afeta 4 arquivos.</p>
  <p><label><input type="radio" name="answer" value="a" checked>
    <strong>A — Manter o shim</strong> → compatibilidade; mais uma release com ele.</label></p>
  <p><label><input type="radio" name="answer" value="b">
    <strong>B — Remover e atualizar os callers</strong> → limpeza; +1 rodada de review.</label></p>
  <p>Use + Add note para registrar uma observação.</p>
  <p><strong>Se A:</strong> segue o review com o shim.</p>
  <p><strong>Se B:</strong> o coder atualiza 4 callers; review reavalia.</p>
  <p>Sua resposta retoma este worker no mesmo turno. Nenhuma ação de push,
  PR, merge, close ou cleanup será executada.</p>
</form>
```

What the owner sees in the worker child tab (Tern native form in the worker's
`tv-dock`):

| Area | Content |
| --- | --- |
| Worker pane | the worker's transcript, current diff/context |
| Form | short question, context inside the form (current state/why), A/B with consequences, `+ Add note`, `Cancel`/`Submit` |
| Visual preview | optional local PNG/SVG/Mermaid in its own block; no `<details>`, no image in a label/table cell |

The owner focuses the worker tab (Rail, `tern-delegate show <name>`, or
`tern focus <pane>`), selects **B**, and clicks **Submit**. The `ask` tool
returns the form data to the worker in the same turn:

```json
{"answer": "b"}
```

The worker resumes, records the decision in its completion, and the manager
receives the completion later through `--notify-parent`. The manager never
copies the question or the answer into its chat.

### Live evidence

- A real `tern-delegate` worker launched **without** `--readonly`/`--no-subagents`
  had `ask`: `tern process` showed no `--tools`; the form opened in the worker
  child tab; the owner clicked **B + Submit**; `tern-delegate read` returned
  `{"path": "b"}`. This is the observed flow.
- After local patch `0004`, real workers with `--readonly` (`read,grep,glob,ask`)
  and `--no-subagents` (`read,edit,write,bash,grep,glob,ask`) also showed the
  form; the read-only worker received `{"path": "b"}` after the same B + Submit.
- The earlier `ask-render-test` worker was a real restricted worker
  (`--no-subagents`/`--readonly`) before 0004, not a subagent; it blocked
  because `ask` was absent from its tool list. 0004 fixes new workers; a live
  worker keeps its launch tools and needs stop + handoff + recreate.
- Full reproduction and limits: `docs/tern-worker-questions.md`.


## Independent findings — worker booldeck

When findings are independent yes/no items, the worker can use the deck in its
own pane (`templates/worker-question-deck.html`; spec example
`examples/worker-question-deck.spec.json`):

```html
<form>
  <h1>Findings de #123 — corrigir ou aceitar?</h1>
  <p><strong>Contexto:</strong> dois findings independentes da review R2.</p>
  <p>Use ✎ (ou ↑) em cada card para registrar uma nota antes de enviar.</p>
  <booldeck yes="Corrigir" no="Aceitar">
    <card name="f1">
      <p>Corrigir a mensagem de cache?</p>
      <p>minor · src/x.ts:42 · Se corrigir: +1 rodada de review; se aceitar:
      registrar no completion.</p>
    </card>
    <card name="f2">
      <p>Adicionar o teste de expiração?</p>
      <p>major · src/cache.ts:88 · Se corrigir: +1 teste; se aceitar: registrar
      a cobertura como pendência.</p>
    </card>
  </booldeck>
  <p>Sua resposta retoma este worker no mesmo turno; nenhuma ação de push, PR,
  merge, close ou cleanup será executada. Se a resposta mudar plano/escopo/
  aceitação, pare e reporte ao manager antes de agir.</p>
</form>
```

This is a worker-level question, not a manager landing form. The manager
records the waiting worker/pane/topic and does not ask the findings itself. A
manager owner-decision form never offers fix-or-accept for a finding.

## Fallback — no `ask` in the worker

If the worker's harness or tool list has no `ask`, the worker states the
fallback explicitly and writes the same short question in its own pane, with
the context/current state included, then ends the turn. The owner focuses the
worker tab and types the answer in the worker's composer; the worker continues
on the next turn. The manager does not relay; it may point to the tab in one
line. This is the fallback for subagents, non-OMP harnesses, or a render
failure. A manager relay is the last resort only when the worker pane cannot
be reached.
