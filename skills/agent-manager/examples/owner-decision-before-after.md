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
- PR: #124 https://github.com/owner/repo/pull/124 (open, head 4f2a1c)
- Head: 4f2a1c
- Commits: 4f2a1c, 91ab2d
- Diff: 4 files, +80/−12; files: ...
- Checks: pnpm test — pass
- Review rounds: R1 reviewer/model 7/8 changes; R2 same reviewer 9/8 approve
- Findings remaining: [minor] src/x.ts:42 — mensagem de erro pode ser mais clara
- Risks/limitations: rollout depende do plano pago
- Decisions taken during implementation: mantido o gate de review existente
- Follow-ups (not created): nenhum

Decision needed: authorize the manager/workers to merge PR #124
(https://github.com/owner/repo/pull/124) into main, close the issue and remove
the worktree.
Recommendation: A — land now.
Options: A land now | B keep the PR open | C hold | D request changes.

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
passam, review 9/8, PR #124 aberta e sem merge, o finding menor de src/x.ts:42
foi aceito pelo owner na aba do worker, e o rollout depende do plano pago.
Preciso decidir agora se autorizo o landing.
Opções: A land now (recomendada) · B manter o PR aberto · C hold · D request changes.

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
  <p><strong>Contexto:</strong> #123 adiciona a política de fonte e o guia de
  operação; head 4f2a1c, checks passam, review 9/8, o finding menor de
  src/x.ts:42 foi aceito na aba do worker, e o rollout depende do plano pago.
  Preciso decidir agora se autorizo o landing; A/B/C/D e tradeoffs estão na
  tabela abaixo.</p>
  <p><strong>Fatos atuais:</strong> Checks pass · review R1 7/8; R2 9/8 ·
  head 4f2a1c · PR #124 open, unmerged</p>
  <p><strong>PR:</strong> #124 https://github.com/owner/repo/pull/124 — open,
  head 4f2a1c</p>
  <p><img src="file:///home/<you>/git/gestor/decision-previews/123/preview.svg"
          alt="Comparação visual das opções"></p>

  <table>
    <tr><th>Fato</th><th>A — Aterrissar</th><th>B — Manter o PR aberto</th>
        <th>C — Segurar</th><th>D — Pedir mudanças</th></tr>
    <tr><td><strong>Merge</strong></td><td>agora</td><td>depois</td>
        <td>nada</td><td>depois do fix</td></tr>
    <tr><td><strong>Risco</strong></td><td>baixo</td><td>mínimo</td>
        <td>nenhum</td><td>baixo</td></tr>
    <tr><td><strong>Se aprovar</strong></td><td>merge, close e cleanup</td>
        <td>PR fica aberto; merge fica pendente</td><td>nada muda; issue waiting-owner</td>
        <td>nova rodada; nada lands agora</td></tr>
  </table>

  <p><strong>Escolha uma opção:</strong></p>
  <p><label><input type="radio" name="decision" value="land" checked>
    <strong>A — Aterrissar</strong></label></p>
  <p><label><input type="radio" name="decision" value="pr">
    <strong>B — Manter o PR aberto</strong></label></p>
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
    <tr><td><strong>Issue</strong></td><td>owner/repo#123 — issue comment #123</td></tr>
  </table>

  <p><strong>Findings restantes (evidência; resolvido na aba do worker):</strong></p>
  <ul><li><strong>[minor]</strong> <code>src/x.ts:42</code> — mensagem de erro
  pode ser mais clara — aceito pelo owner na aba do worker</li></ul>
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
block-level `<img>` per option, but it is optional for a non-visual decision.

### Visual change: screenshots are required test evidence

When this decision lands a **visual change**, the generated form must include
the actual modified surface, not only the composite option preview or a prose
description. Use `visual_required: true` and a `visual_evidence` entry per
changed surface/viewport/theme:

```json
{
  "visual_required": true,
  "visual_evidence": [
    {
      "label": "After — 390px dark",
      "before": "<path>/before-390-dark.png",
      "after": "<path>/after-390-dark.png",
      "viewport": "390x844",
      "theme": "dark",
      "state": "empty error"
    }
  ]
}
```

The helper renders each path as a block-level `<img>`; put the same paths/links
in the issue comment. The reviewer must have checked the screenshots against
the diff before this form is asked. If the change is non-visual or has no
runnable surface, use `visual_evidence_note` with that explicit limitation.

### Booldeck is a worker question, not this manager form

Findings triage (accept/fix a Minor or Important, implementation/UX choices)
is not a manager owner-decision: the responsible worker asks it in its own
pane with `templates/worker-question-deck.html`. The manager's landing form
above uses the radio form, shows resolved findings as evidence, and never
offers a fix-or-accept finding option. See
`examples/worker-question-before-after.md` for the worker deck.

## Content mapping

| Old text field | New form area |
| --- | --- |
| Decision context | inside the ask form (problem, current state/facts, why now, options/tradeoffs); a brief chat preamble is optional/secondary |
| Title and exact action | `<h1>` and the bold exact-action line |
| Summary of what changed | "O que mudou" list |
| Branch, HEAD, commits, diff, checks, review, issue link | "Evidência essencial" table; worktree and follow-ups in the issue comment |
| PR URL (open PR, unmerged) | its own `PR` line above the preview and choices (not in the evidence table); the same URL in the issue comment |
| Visual-change screenshots and limitation | block-level before/after `<img>` blocks near the top of the form; paths/links in the issue comment; or explicit non-visual/no-surface note |
| Resolved findings and severity/file:line (evidence only) | "Findings restantes" list; no fix/accept option |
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
