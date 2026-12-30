# Owner decision — before/after

Same synthetic decision, same facts, two presentations. The full record stays
in the issue comment either way; only the owner-facing surface changes.

## Before — a wall of text, then a basic radio form

```text
Decision request — owner/repo#123 — Publicar #123? (one issue only)

What was done, by area:
- core: policy de fonte
- docs: guia de operação

Evidence:
- Branch: task/123-example (base main), worktree ~/git/repo-worktrees/123
- PR: not opened yet
- Head: 4f2a1c
- Commits: 4f2a1c, 91ab2d
- Diff: 4 files, +80/−12; files: ...
- Checks: pnpm test — pass
- Review rounds: R1 reviewer/model 7/8 changes; R2 same reviewer 9/8 approve
- Findings remaining: [minor] src/x.ts:42 — mensagem de erro pode ser mais clara
- Risks/limitations: rollout depende do plano pago
- Decisions taken during implementation: mantido o gate de review existente
- Follow-ups (not created): nenhum

Decision needed: authorize the manager/workers to push 4f2a1c, open the PR
with Closes #123, merge it into main, close the issue and remove the worktree.
Recommendation: A — land now.
Options: A land now | B push + PR only | C hold | D request changes.

If you approve: ...
If you hold: ...
If you want changes: ...
```

The form below it shows only three bare radio rows. The owner has to read the
wall to understand what is being decided, what each choice costs, and what the
findings/risks are.

## After — concise context, then a compact visual form

Chat:

```text
#123 adiciona a política de fonte e o guia de operação; head 4f2a1c, checks
passam, review 9/8, resta apenas um finding menor em src/x.ts:42, e o rollout
depende do plano pago. Preciso decidir agora se autorizo o landing.
Opções: A land now (recomendada) · B push + PR only · C hold · D request changes.

Decisão #123 — autorizar o landing? Formulário abaixo.
```

The generated form:

![Comparação visual das opções](owner-decision-preview.svg)

The preview is a side-by-side card, not a paragraph: A has the recommended
badge and the green path; B has the later-merge path; C holds; D sends the
findings back to the coder. The form below it is

```html
<form>
  <h1>Decisão: como publicar #123?</h1>
  <p><strong>Autorizar o landing de #123?</strong></p>
  <p>Checks pass · review R1 7/8; R2 9/8 · head 4f2a1c · PR not opened</p>
  <p><img src="file:///home/<you>/git/gestor/decision-previews/123/preview.svg"
          alt="Comparação visual das opções"></p>

  <table>
    <tr><th>Fato</th><th>A — Aterrissar</th><th>B — Só push + PR</th>
        <th>C — Segurar</th><th>D — Pedir mudanças</th></tr>
    <tr><td><strong>Merge</strong></td><td>agora</td><td>depois</td>
        <td>nada</td><td>depois do fix</td></tr>
    <tr><td><strong>Risco</strong></td><td>baixo</td><td>mínimo</td>
        <td>nenhum</td><td>baixo</td></tr>
    <tr><td><strong>Se aprovar</strong></td><td>merge, close e cleanup</td>
        <td>PR aberto; merge fica pendente</td><td>nada muda; issue waiting-owner</td>
        <td>nova rodada; nada lands agora</td></tr>
  </table>

  <p><strong>Escolha uma opção:</strong></p>
  <p><label><input type="radio" name="decision" value="land" checked>
    <strong>A — Aterrissar</strong></label></p>
  <p><label><input type="radio" name="decision" value="pr">
    <strong>B — Só push + PR</strong></label></p>
  <p><label><input type="radio" name="decision" value="hold">
    <strong>C — Segurar</strong></label></p>
  <p><label><input type="radio" name="decision" value="changes">
    <strong>D — Pedir mudanças</strong></label></p>
  <p>Use + Add note em cada opção para registrar observações antes de enviar.</p>

  <p><strong>Se você segurar:</strong> nada é publicado; branch fica local</p>
  <p><strong>Se pedir mudanças:</strong> findings voltam ao coder; novo review
  antes de novo pedido</p>

  <p><strong>O que mudou:</strong></p>
  <ul><li>core: policy de fonte</li><li>docs: guia de operação</li></ul>

  <p><strong>Evidência essencial:</strong></p>
  <table>
    <tr><td><strong>Branch</strong></td><td>task/123-example</td></tr>
    <tr><td><strong>Head</strong></td><td>4f2a1c</td></tr>
    <tr><td><strong>Commits/diff</strong></td><td>4f2a1c, 91ab2d · 4 files, +80/−12</td></tr>
    <tr><td><strong>Checks</strong></td><td>pnpm test (pass)</td></tr>
    <tr><td><strong>Review</strong></td><td>R1 7/8 changes · R2 9/8 approve</td></tr>
  </table>

  <p><strong>Findings restantes:</strong></p>
  <ul><li><strong>[minor]</strong> <code>src/x.ts:42</code> — mensagem de erro
  pode ser mais clara</li></ul>
  <p><strong>Riscos/limitações:</strong> rollout depende do plano pago</p>
  <p><strong>Decisões já tomadas:</strong> mantido o gate de review existente</p>
  <p>Evidência completa: issue comment #123</p>

  <pre class="mermaid">graph LR; C[commit] --> P[PR]; P --> M[merge]</pre>

  <p><strong>A decisão é sua; o manager e os workers executam a ação aprovada.
  Você não faz push, PR, merge, close ou cleanup.</strong></p>
</form>
```

The picture is at the top of the decision path; the facts table is next; the
evidence and findings are below and can be scrolled. The full record (all
commits, file list, full findings, follow-ups, handoff history) is in the issue
comment; the form's last line points there. A screenshot may be added as a
block-level `<img>` per option, but it is optional.

### When a booldeck is the right shape

A booldeck is for independent yes/no triage, not for A-vs-B. For example,
triage two findings before a landing decision:

```html
<form>
  <h1>Findings de #123</h1>
  <p>Use ✎ (ou ↑) em cada card para registrar uma nota.</p>
  <booldeck yes="Corrigir" no="Aceitar">
    <card name="f1">
      <p>Corrigir o finding menor?</p>
      <p>minor · src/x.ts:42 · Se corrigir: uma rodada extra de review</p>
    </card>
    <card name="f2">
      <p>Aceitar o risco de rollout?</p>
      <p>plano pago · Se aceitar: segue o landing</p>
    </card>
  </booldeck>
</form>
```

## Content mapping

| Old text field | New form area |
| --- | --- |
| Title and exact action | `<h1>` and the bold exact-action line |
| Summary of what changed | "O que mudou" list |
| Branch, HEAD, commits, diff, checks, review | "Evidência essencial" table; worktree, PR status and follow-ups in the issue comment (PR status also in context) |
| Remaining findings and severity/file:line | "Findings restantes" list |
| Risks/limitations | "Riscos/limitações" line |
| Decisions already taken | "Decisões já tomadas" line |
| Approve/hold/changes consequences | option effects + two consequence lines |
| Full evidence | issue comment; the form points to it |

Regenerate this example's form and preview from the checked-in spec:

```sh
python3 ~/.omp/agent/skills/agent-manager/scripts/owner-decision-preview.py \
  ~/ai-environment-portable/skills/agent-manager/examples/owner-decision.spec.json \
  --cwd ~/git/gestor \
  --out-dir ~/git/gestor/decision-previews/123 \
  --theme dark
```

The helper writes `preview.svg` and `form.html`; it does not prove the renderer
worked. Follow `docs/tern-ask-rendering.md` for the Tern verification.
