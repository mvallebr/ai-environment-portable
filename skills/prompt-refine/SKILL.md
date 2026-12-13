---
name: prompt-refine
description: "Refine a short or underspecified instruction into a detailed prompt calibrated for the target executor model, using a separate prompt-refiner subagent (option: stronger/separate-context refiner). Invoke manually with 'prompt-refine:', 'refina:' or 'refina e executa:' followed by the short intent. Use when the user gives a terse request and wants intent expansion before execution."
---

# Prompt Refine — subagent-refined prompts

The user writes short; a separate refiner subagent expands the intent into a
prompt tuned for the model that will execute it. The main agent executes.

## Invocation grammar

`prompt-refine: <intent>` / `refina: <intent>` / `refina e executa: <intent>`

- **intent** — the raw, possibly terse request. Keep it verbatim; never paraphrase it away.
- **executor model** — explicit if the user names one ("para o luna", "pro minimax",
  a model id); otherwise the current session model.
- **execute flag** — "e executa" in the invocation means: show the refined
  prompt and execute it in the same turn. Without it, wait for approval.

## Flow

1. Parse the invocation (intent, executor, execute flag).
2. Spawn the **`prompt-refiner`** subagent (`task` tool, agent `prompt-refiner`)
   with a payload containing: raw intent verbatim, executor model id, and the
   relevant context **carried over from this conversation** — decisions,
   constraints, and plan points already discussed. Extracting and embedding
   that context is the main agent's job; the user never has to re-specify a
   file or repeat the discussion. Only if the source material is too long to
   embed, read the relevant excerpts from where it lives and embed those. The
   refiner runs in a separate context on purpose — it sees only the payload,
   never the live conversation.
3. Present the result: the refined prompt verbatim in a code block, then the
   refiner's assumptions (and blocking questions, if any). If the refiner
   returned only questions, ask them and stop. Also state, in one line, what
   conversation context you carried into the payload, so the user can spot
   omissions.
4. Execute:
   - With the execute flag: run the refined prompt now, stating that you are
     doing so.
   - Without it: wait for approval or edits. The user may also say "executa"
     in the next message.
5. When executing, follow the refined prompt as written. Do not silently
   re-expand or alter it; if it is wrong or underspecified in execution,
   report that instead of improvising around it.

## Executor calibration profiles

The refiner applies the profile for the executor model (fallback: generic):

- **openai-codex/gpt-6-luna / sol (ChatGPT/Codex models)** — direct imperative
  instructions, explicit constraints and done-criteria, no hedging or filler;
  mark independent steps when parallel execution helps.
- **minimax/MiniMax-M3.1-Flash (and MiniMax generally)** — fully detailed
  step-by-step instructions, explicit output format stated up front, stable
  context prefix first (cache-friendly), enumerate edge cases explicitly.
- **minimax/DeepSeek-Flash, opencode-go/deepseek-v4.1-flash (DeepSeek Flash)** —
  structured sections (goal / context / steps / output schema), concrete
  negative constraints ("do not X because Y", not generic "be careful"),
  explicit reasoning-effort hint when relevant.
- **minimax/MiniMax-M4** — brief high-level goal plus constraints; a strong
  model fills gaps, so avoid over-specification that boxes it in.
- **Generic / unknown model** — structured and detailed: goal, context,
  constraints, numbered steps, explicit output format and done-criteria.

## Guardrails

- The refined prompt must be **self-contained**: the executor needs no
  conversation history to follow it.
- **Never invent facts** — paths, file names, APIs, numbers, prior decisions.
  Anything inferred is listed under assumptions, marked `[ASSUMPTION]`.
- Preserve load-bearing user wording (names, values, prohibitions) verbatim.
- If ambiguity blocks execution, the refiner returns questions instead of a
  prompt; relay them, do not guess.
- One refinement pass by default. Re-refine only if the user asks.

## Model choice for the refiner

Default refiner agent: `prompt-refiner` (`openai-codex/gpt-6-luna` at max
reasoning — cheap and strong, separate context). If the executor is already
that model or stronger, the separate context is still the point; do not
substitute M4-class opt-in models as refiner unless the user explicitly asks.
