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
`~/.config/tern-delegate/config.toml` may instead pin the model; declare it
with `--model` when dispatching.

### Decision: Tern-delegate model catalog route (2026-12-30)

`tern-delegate`'s OMP driver (`drivers/omp.py`) accepts only model routes
whose provider and model appear under `providers` in
`~/.omp/agent/models.yml`. OMP's built-in providers `openai-codex` (policy
default `luna-reviewer` → `openai-codex/gpt-6-luna`) and `opencode-go`
(first fallback `muse-reviewer` → `opencode-go/muse-ember-1.1`) are absent from
that file, so `tern-delegate` rejects them before launch even though `omp`
itself can run them.

**Decision:** do not duplicate the built-in providers in `models.yml` (their
auth/endpoints are owned by OMP's built-in catalog; duplicating them risks
route conflicts). For `tern-delegate` in this environment, select the first
reviewer-policy fallback whose route is declared in `models.yml`:
`deepseek-minimax-reviewer` → `minimax/DeepSeek-Flash:max`. The Tern
`coder` and `reviewer` roles default to `minimax/DeepSeek-Flash:max`, and the
Tern recipe passes it explicitly. `reviewer-policy.yaml` is unchanged: Luna
remains the policy default wherever the harness exposes it. Revisit this
decision if `tern-delegate` starts reading OMP's built-in catalog or
`models.yml` declares `openai-codex`/`opencode-go`.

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
  --cwd "<worktree>" --model minimax/DeepSeek-Flash:max --wait

# reviewer — first available policy fallback in the Tern-delegate catalog
# (deepseek-minimax-reviewer): luna/muse routes are not in models.yml
tern-delegate send reviewer "<reviewer standby brief>" \
  --name <project>-<issue>-reviewer --title "<project>#<issue> · reviewer" \
  --cwd "<worktree>" --readonly --model minimax/DeepSeek-Flash:max --wait
```

For follow-up rounds target the existing worker name and keep its model (do
not pass a different `--model` to a live worker). If the model/route is dead,
the policy falls back, or the user requests a model/harness change:

- stop the old worker (`tern-delegate stop <name>`) and start a replacement
  with the same name and explicit `--model` (the launch fingerprint includes
  the model, so `--fresh` alone cannot switch it), or use `<name>-2`;
- seed the replacement with `templates/handoff-summary.md`.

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
