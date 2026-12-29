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
| `muse-reviewer` | omp | `opencode-go/muse-ember-1.1-free` |
| `deepseek-minimax-reviewer` | omp | `minimax/DeepSeek-Flash:max` |
| `deepseek-reviewer` | omp | `opencode-go/deepseek-v4.1-flash:max` |
| `deepseek-opendesign-reviewer` | omp | `open-design/deepseek-v4.1-flash-eco:max` |
| `kimi-reviewer` | omp | `open-design/kimi-k3.2-flash-eco:high` |
| `minimax-reviewer` | omp | `minimax/MiniMax-M3.1-Flash:max` |
| `minimax-m4-reviewer` (opt-in) | omp | see `optional/omp/minimax-m4-reviewer.md` |
| `astra-reviewer` (opt-in) | omp | `openai-codex/gpt-6.3-astra` |

The table above mirrors the model lines in `extras/omp-agents/`; if they
differ, the agent file and the policy win. A worker role in
`~/.config/tern-delegate/config.toml` may instead pin the model; declare it
with `--model` when dispatching.

## User-requested harness

The user may ask for a different harness for the coder or the reviewer (for
example "review with Codex"). Honor that request only when a matching role is
configured (e.g. `codex`, or an ACP role for Claude/other agents). The
reviewer policy still governs **which reviewer** is chosen and what happens
when it is unavailable: a policy fallback or quota exhaustion may force a
different model or harness.

## Switching reviewer while keeping context

A live worker's harness cannot be changed in place. On policy fallback, quota
exhaustion, or a requested harness change:

1. Detect the trigger from the worker result/error (rate limit, quota,
   unavailable model, explicit user request).
2. Ask the previous reviewer for a concise final packet (score, findings,
   open questions, verdict) if it has not already delivered one.
3. Write `templates/handoff-summary.md` in the manager: task + acceptance
   criteria, branch/worktree and current commit/diff, prior findings and
   decisions, rounds already done, what the new reviewer must verify, and the
   policy reason for the switch.
4. Replace the reviewer worker: stop the old one and create
   `<project>-<issue>-reviewer-2` with the new harness role/model and the
   handoff as its first prompt, or use `--fresh` on the same name when idle
   and the adapter supports it. Keep the coder worker whenever possible.
5. Update the issue's `<!-- agent-manager:sessions -->` comment and the local
   ledger with the handoff row (old worker/harness → new worker/harness,
   reason, session refs).

The same handoff procedure applies when the coder changes harness/model: keep
the branch/worktree, carry the task brief and current diff, and continue the
review loop with the same reviewer if it is still suitable.
