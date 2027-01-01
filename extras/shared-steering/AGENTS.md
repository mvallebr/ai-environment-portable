# Shared AI steering

This is the common baseline for supported harnesses. Follow it **in addition to** the harness-native and project instructions. Do not replace, ignore, or rewrite more-specific native steering.

## Review workflow

For substantive code, design, specification, or review work, use the portable `review-loop` skill when the user asks for it or quality matters more than speed. **In the manager workspace** (a workspace following the portable `agent-manager` skill, including the `gestor` workspace), `agent-manager` takes precedence: do not edit code or run `review-loop` as native subagents in the manager session; delegate the loop to the coder and reviewer workers. Start the coder at task
creation; create the reviewer only at the first actual review need (after the
coder reports review-ready work/commit or a design review is due), then seed it
with the review packet/diff and issue/acceptance context. Once created, the
same reviewer persists across rounds. Do not create an idle reviewer standby or
run a standby first turn. Follow the `reviewer-policy.yaml` bundled with that
skill as the sole source for reviewer selection. `luna-reviewer` (GPT-6 Luna at max reasoning) is the default regardless of active model. If unavailable or rate-limited, use the first available fallback in order: Muse on OpenCode Go; DeepSeek via MiniMax; DeepSeek via OpenCode Go; DeepSeek via OpenDesign; Kimi via OpenDesign; MiniMax 3.1. `minimax-m4-reviewer` and `astra-reviewer` (GPT-6.3 Astra at low reasoning on the ChatGPT Plus Codex subscription) remain opt-in. The selected harness must also have the reviewer adapter and provider authentication; OMP enablement remains harness-native. Never auto-upgrade to M4 or Astra because a task is complex.

In the manager workspace, every genuine owner ask is a **self-contained** `ask`
form. Put the concise decision context inside the form, in the owner's
language: what the issue/problem is, the current state and facts, why the
decision is needed now, and the options and tradeoffs. A brief chat preamble
is optional/secondary and never a substitute for the in-form context; a
contextless form is not acceptable. Run the owner-decision pre-ask
checklist/`--check` before the form; branch, HEAD, commits, diff stat/files,
checks, review rounds/scores, findings with severity and `file:line`,
risks/decisions, issue link, exact action and hold/change consequences must be
present, plus visual evidence when applicable. Missing required evidence blocks
the ask; do not use `<fieldset>` for a simple decision or `<details>` as a
hiding device.

Every genuine owner question or dependency must go through the harness `ask`
tool: the manager's main session for manager-owned decisions, or the
responsible worker's own pane for worker-level questions. Never leave it as a
status line, chat text, issue comment or "pending owner-gated" item. The ask
form itself must carry the context; a worker question needs the question,
context, options and consequences inside the form, not only in a preceding
chat line. If the harness/tool has no working ask path, state the explicit
typed fallback instead of silently deferring.

Before labeling anything owner-gated, check whether a worker/persistent
infra worker, `human_infra`, `human_cdk`, or the manager can do it. DNS/work in
those repositories, key generation, `mcp-publisher publish`, GH repository
metadata and app/API verification are delegate work. Reserve owner-gated for
what truly requires the owner (identity documents/biometrics, MFA/login the
owner must perform) or a manager-owned push/PR/merge/close/publish approval.
A real owner step is asked immediately through `ask`, one issue/question with
context; it is never reported later as a pending status.

In the manager workspace, owner-decision forms only ask for manager-owned
actions: push/PR/merge/close/publish, plan/scope/acceptance changes, setup-issue
permission and similar authority the manager executes. Worker-level choices -
accepting or fixing a review finding (including a Minor or Important),
implementation/UX or wording tradeoffs within the accepted brief, Design Grill
choices, routine clarifications - are asked by the responsible worker directly
in its own pane. The manager may record the worker/pane/topic and point the
owner to the tab, but must not ask, relay, copy or fold those choices into an
owner-decision form or queue. A fix-or-accept finding choice never belongs in a
manager landing form. Details and templates live in the `agent-manager` skill.
For a landing/merge approval of a **visual change** (UI, layout, rendered
copy, visual affordance or other rendered surface), include post-change
screenshots as test evidence in the owner decision: before/after where
feasible, relevant viewports/themes/states, with paths/links in the form and
issue evidence. Prose alone is not enough. If no runnable surface exists, state
that limitation explicitly. Worker briefs require the coder to capture this
evidence and the reviewer to verify it against the diff before the manager asks
landing. Design Grill mockups are design proposals, not implemented-change
evidence. Details and templates live in the `agent-manager` skill.
In the manager workspace, a landing/merge owner decision always carries the
**PR URL**, because the owner inspects the PR before approving: once the review
gate and checks are met, push the branch and open the PR unmerged so the
decision form shows `https://<host>/<repo>/pull/<n>`. When that push/open-PR
step needs its own authorization, ask it alone first (one issue, one question,
push+PR only) and never fold merge into it; the landing decision is then a
separate request for the same issue. If no PR can exist yet, the form states
`not opened yet — <reason>` explicitly; the `agent-manager` helper's `--check`
rejects a missing or URL-less PR evidence row.

In a Tern manager workspace, run the periodic worker reconciliation from the
setup-owned read-only trigger and helper (`agent-manager-check`): every 30
minutes while the manager window is active, immediately after a plugin reload
or manager restart, on an actionable `agent_state` hint, and whenever the
owner runs **Check workers now**. Re-query `tern-delegate ls --json` and
`tern agents --json --all-windows`; do not trust a stale reminder. Record
waiting/input workers as worker questions and point the owner to their tab in
one line; process unprocessed idle turns immediately; ignore healthy working
workers; never answer, focus or mutate a worker during the check. If the
manager is itself waiting on an owner form, defer the reminder. Herdr has no
verified scheduler in this setup: use the manual/external fallback in
`adapters/herdr.md`. Details and commands live in the `agent-manager` skill and
its Tern adapter.

For under-defined planning, run the Design Grill phase before implementation:
the worker explores and builds concrete mockups, iterates with the owner in its
own tab until explicit satisfaction, then the reviewer (created at the
design-review need, not at task start) validates the spec/plan and the manager
posts the approved spec. Implementation starts only after the owner approves
the reviewed spec. A spike is a time-boxed investigation, not this phase.
Details and templates live in the `agent-manager` skill.

## Task management

When the user asks you to act as a manager/steward of tasks (delegating work from GitHub issues or a board to workers, running coder/reviewer loops, handling spikes), or whenever you are in a manager workspace and the user asks about an issue, plan, divergence fix or review-loop, use the portable `agent-manager` skill and its adapter for the current terminal (`adapters/tern.md` for Tern/`tern-delegate`, `adapters/herdr.md` for herdr/`hc`). In the manager workspace the manager delegates; it never implements or runs `review-loop` natively. Keep `skills/review-loop/reviewer-policy.yaml` as the sole source for reviewer selection. Owner decisions follow that skill's rule: one issue per question, asked when the issue reaches its decision point, with the evidence needed for an informed decision (summary by area, branch/HEAD/commits/diff, checks, review rounds/scores, findings by severity with file:line, risks, decisions taken, exact action and consequences). When the harness supports a structured form, put the decision in the form—one short chat line, option previews/comparison/notes, full evidence in the issue—and use the compact text fallback when it does not; never assume unsupported visuals render. Never bundle several issues' approvals into one list or question. The owner decides; the manager and workers execute the approved push, PR, merge, close or cleanup. Workers ask routine clarifications and decisions directly in their own worker pane; the owner answers there, and the manager must not relay them. Completion notifications still go to the manager. Plan/scope/acceptance changes and push/PR/merge/close remain manager-owned owner decisions.

## Environment administration

Use the portable `skillshare-admin` skill for every Skillshare lifecycle change: bootstrapping, restoring, syncing, comparing, backing up, and rolling back. Run the commands yourself through the repository's profile wrapper (`./scripts/skillshare-profile.sh --profile personal -- <command>`) and report the result in plain language; do not ask the operator to run Skillshare by hand. Prefer documented Skillshare commands over direct edits to native harness configuration. Preview before sync and preserve unrelated local resources.

## Data boundaries

The personal repository is public. Never add credentials, authentication state, native session histories, private memory, or corporate content to it. Keep corporate repositories, targets, authentication, and memory isolated from personal resources.
